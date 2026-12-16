import { requireSupabase } from './supabase'

const localize = (row, language, fields) => {
  const result = { ...row }
  if (language === 'rw') {
    for (const field of fields) {
      if (row[`${field}_rw`]) result[field] = row[`${field}_rw`]
    }
  }
  return result
}

const isMissingTableError = (error) =>
  error?.code === '42P01' || error?.code === 'PGRST205'
const isMissingRelationshipError = (error) =>
  error?.code === 'PGRST200' || error?.code === 'PGRST201'

const parseOptions = (options) => {
  if (Array.isArray(options)) return options
  if (typeof options === 'string') {
    try {
      const parsed = JSON.parse(options)
      return Array.isArray(parsed) ? parsed : []
    } catch {
      return []
    }
  }
  return []
}

const normalizeQuestions = (questions, language) =>
  (Array.isArray(questions) ? questions : [])
    .filter(Boolean)
    .map((question) => ({
      ...question,
      options: parseOptions(question.options),
      options_rw: question.options_rw ? parseOptions(question.options_rw) : question.options_rw,
    }))
    .filter((question) => Array.isArray(question.options) && question.options.length > 0)
    .map((question) => localize(question, language, ['prompt', 'options']))
    .sort((a, b) => (a.position || 0) - (b.position || 0))

async function loadQuizQuestions(supabase, quiz, language) {
  const embeddedQuestions = normalizeQuestions(quiz.questions, language)
  if (embeddedQuestions.length) return embeddedQuestions

  const questionFields =
    'id,prompt,prompt_rw,options,options_rw,position,question_type'
  const { data, error } = await supabase
    .from('questions')
    .select(questionFields)
    .eq('quiz_id', quiz.id)
    .order('position')
  if (error && !isMissingTableError(error)) throw error
  if (data?.length) return normalizeQuestions(data, language)

  const { data: alternateData, error: alternateError } = await supabase
    .from('quiz_questions')
    .select(questionFields)
    .eq('quiz_id', quiz.id)
    .order('position')
  if (alternateError && !isMissingTableError(alternateError)) {
    throw alternateError
  }
  return normalizeQuestions(alternateData, language)
}

export async function getCourseQuiz(courseId, quizId, language = 'en') {
  const supabase = requireSupabase()
  const filters = (query) => {
    let filtered = query
    if (quizId) {
      filtered = filtered.eq('id', quizId)
    } else {
      filtered = filtered
        .eq('course_id', courseId)
        .eq('published', true)
        .eq('is_final', true)
        .eq('level', 'Beginner')
    }
    return filtered
  }

  const { data: embeddedData, error: embeddedError } = await filters(
    supabase
      .from('quizzes')
      .select(
        'id,title,title_rw,passing_score,is_final,level,practical_tasks,questions(id,prompt,prompt_rw,options,options_rw,position,question_type)'
      )
  ).maybeSingle()

  let data = embeddedData
  let error = embeddedError

  if (isMissingRelationshipError(error)) {
    const result = await filters(
      supabase
        .from('quizzes')
        .select(
          'id,title,title_rw,passing_score,is_final,level,practical_tasks'
        )
    ).maybeSingle()
    data = result.data
    error = result.error
  }

  if (error) throw error
  if (!data) return null

  return {
    ...localize(data, language, ['title']),
    questions: await loadQuizQuestions(supabase, data, language),
    practical_tasks: Array.isArray(data.practical_tasks)
      ? data.practical_tasks
      : [],
  }
}

export async function submitQuiz(quizId, answers, language = 'en') {
  const { data, error } = await requireSupabase().rpc('submit_quiz_attempt', {
    p_quiz_id: quizId,
    p_answers: answers,
    p_language: language,
  })
  if (error) throw error
  return data
}

export async function getStudentAttempts(studentId, language = 'en') {
  const { data, error } = await requireSupabase()
    .from('quiz_attempts')
    .select(
      'id,score,passed,submitted_at,quizzes(course_id,is_final,level,title,title_rw,courses(title,title_rw))'
    )
    .eq('student_id', studentId)
    .order('submitted_at', { ascending: false })
  if (error) throw error
  return (data || []).map((attempt) => ({
    ...attempt,
    quizzes: attempt.quizzes
      ? {
          ...localize(attempt.quizzes, language, ['title']),
          courses: attempt.quizzes.courses
            ? localize(attempt.quizzes.courses, language, ['title'])
            : null,
        }
      : null,
  }))
}
