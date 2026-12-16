import { requireSupabase, supabaseConfigured } from './supabase'

const localized = (row, language, fields) => {
  const result = { ...row }
  if (language === 'rw') {
    for (const field of fields) {
      if (row[`${field}_rw`]) result[field] = row[`${field}_rw`]
    }
  }
  return result
}

const asCourse = (row, language = 'en') => {
  const course = localized(row, language, [
    'title',
    'description',
    'category',
    'duration',
  ])
  const lessons = (row.lessons || [])
    .map((lesson) => localized(lesson, language, ['title', 'content']))
    .sort((a, b) => (a.position ?? 0) - (b.position ?? 0))
  const quizzes = (row.quizzes || []).map((quiz) =>
    localized(quiz, language, ['title'])
  )
  const sections = (row.course_sections || [])
    .map((section) => ({
      ...localized(section, language, ['title', 'description']),
      lessons: lessons.filter((lesson) => lesson.section_id === section.id),
      quiz: quizzes.find((quiz) => quiz.section_id === section.id) || null,
    }))
    .sort((a, b) => (a.position ?? 0) - (b.position ?? 0))

  return {
    ...course,
    categoryKey: row.category,
    lessonsCount: row.lessons_count ?? lessons.length,
    students: row.enrollment_count ?? 0,
    level: row.difficulty || row.level || 'Beginner',
    duration: course.duration || 'Self-paced',
    instructor: row.instructor || 'Smart Academy',
    lessons,
    sections,
    levels: ['Beginner', 'Intermediate', 'Advanced'].map((level) => ({
      name: level,
      sections: sections.filter(
        (section) =>
          (section.level || 'Beginner').toLowerCase() === level.toLowerCase()
      ),
      assessment:
        quizzes.find(
          (quiz) =>
            quiz.is_final &&
            (quiz.level || '').toLowerCase() === level.toLowerCase()
        ) || null,
    })),
    finalQuiz:
      quizzes.find(
        (quiz) =>
          quiz.is_final && (quiz.level || '').toLowerCase() === 'advanced'
      ) ||
      quizzes.find((quiz) => quiz.is_final) ||
      null,
  }
}

export async function getCourses(language = 'en') {
  if (!supabaseConfigured) {
    return { courses: [], source: 'unconfigured' }
  }
  const { data, error } = await requireSupabase()
    .from('courses')
    .select('*, lessons(id)')
    .eq('published', true)
    .order('created_at', { ascending: false })
    .order('title')
  if (error) throw error
  return {
    courses: (data || []).map((row) =>
      asCourse({ ...row, lessons_count: row.lessons?.length ?? 0 }, language)
    ),
    source: 'live',
  }
}

export async function getCourse(id, language = 'en') {
  if (!supabaseConfigured) {
    return null
  }
  const { data, error } = await requireSupabase()
    .from('courses')
    .select(
      '*, lessons(*), course_sections(*), quizzes(id,title,title_rw,section_id,is_final,level,passing_score)'
    )
    .eq('id', id)
    .single()
  if (error) {
    if (error.code === 'PGRST116') return null
    throw error
  }
  return asCourse(data, language)
}

export async function enrollInCourse(courseId) {
  const client = requireSupabase()
  const { data: userData, error: userError } = await client.auth.getUser()
  if (userError) throw userError
  if (!userData.user) {
    throw new Error('Sign in before enrolling in a course.')
  }
  const { error } = await client.from('enrollments').upsert(
    { student_id: userData.user.id, course_id: courseId },
    { onConflict: 'student_id,course_id', ignoreDuplicates: true }
  )
  if (error) throw error
}

export async function getStudentLearning(studentId, language = 'en') {
  const client = requireSupabase()
  const [
    { data: enrollments, error: enrollmentError },
    { data: progress, error: progressError },
  ] = await Promise.all([
    client
      .from('enrollments')
      .select(
        'id, course_id, enrolled_at, courses(id,title,title_rw,category,category_rw,description,description_rw,thumbnail_url,duration,duration_rw,difficulty,lessons(id,position,section_id),course_sections(id,level))'
      )
      .eq('student_id', studentId)
      .order('enrolled_at', { ascending: false }),
    client
      .from('lesson_progress')
      .select('lesson_id,completed_at,lessons(course_id)')
      .eq('student_id', studentId)
      .not('completed_at', 'is', null),
  ])
  if (enrollmentError) throw enrollmentError
  if (progressError) throw progressError

  const progressByCourse = new Map()
  for (const item of progress || []) {
    const courseId = item.lessons?.course_id
    if (!courseId) continue
    if (!progressByCourse.has(courseId)) {
      progressByCourse.set(courseId, new Set())
    }
    progressByCourse.get(courseId).add(item.lesson_id)
  }

  return (enrollments || []).map((row) => {
    const course = row.courses
      ? asCourse(
          { ...row.courses, lessons_count: row.courses.lessons?.length },
          language
        )
      : null
    const courseLessonIds = new Set(
      (course?.lessons || []).map((lesson) => lesson.id)
    )
    const completedLessons = new Set(
      [...(progressByCourse.get(row.course_id) || [])].filter((lessonId) =>
        courseLessonIds.has(lessonId)
      )
    )
    const orderedLessons = [...(course?.lessons || [])].sort(
      (a, b) => (a.position ?? 0) - (b.position ?? 0)
    )
    const nextLesson = orderedLessons.find(
      (lesson) => !completedLessons.has(lesson.id)
    )

    return {
      ...row,
      course,
      completedCount: completedLessons.size,
      continueLessonId:
        nextLesson?.id || orderedLessons.at(-1)?.id || null,
      levelProgress: (course?.levels || []).map((level) => {
        const levelLessons = level.sections.flatMap(
          (section) => section.lessons || []
        )
        const completedInLevel = levelLessons.filter((lesson) =>
          completedLessons.has(lesson.id)
        )
        return {
          name: level.name,
          lessonCount: levelLessons.length,
          completedCount: completedInLevel.length,
          complete:
            levelLessons.length > 0 &&
            completedInLevel.length === levelLessons.length,
          continueLessonId:
            levelLessons.find((lesson) => !completedLessons.has(lesson.id))
              ?.id || null,
        }
      }),
    }
  })
}

export async function setLessonComplete(lessonId, completed = true) {
  const client = requireSupabase()
  const { data: userData, error: userError } = await client.auth.getUser()
  if (userError) throw userError
  if (!userData.user) {
    throw new Error('Sign in to save lesson progress.')
  }
  const payload = {
    student_id: userData.user.id,
    lesson_id: lessonId,
    completed_at: completed ? new Date().toISOString() : null,
  }
  const { error } = await client
    .from('lesson_progress')
    .upsert(payload, { onConflict: 'student_id,lesson_id' })
  if (error) throw error
}

export async function getLessonProgress(studentId, lessonIds) {
  if (!lessonIds.length) return new Set()
  const { data, error } = await requireSupabase()
    .from('lesson_progress')
    .select('lesson_id')
    .eq('student_id', studentId)
    .in('lesson_id', lessonIds)
    .not('completed_at', 'is', null)
  if (error) throw error
  return new Set((data || []).map((item) => item.lesson_id))
}

export async function getStudentNotifications(studentId) {
  const { data, error } = await requireSupabase()
    .from('notifications')
    .select('id,title,message,read_at,created_at')
    .eq('recipient_id', studentId)
    .order('created_at', { ascending: false })
    .limit(5)
  if (error) throw error
  return data
}
