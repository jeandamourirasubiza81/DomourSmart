import { createClient } from '@supabase/supabase-js'

const MAX_QUESTION_LENGTH = 2000
const MAX_CONTEXT_LENGTH = 14000

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })
}

function localizedValue(row, field, language) {
  if (language === 'rw' && row[`${field}_rw`]) {
    return row[`${field}_rw`]
  }
  return row[field]
}

function buildLessonContext(lesson, language) {
  const fields = [
    'introduction',
    'definition',
    'importance',
    'content',
    'learning_objectives',
    'prerequisites',
    'key_terms',
    'worked_examples',
    'step_by_step',
    'code_examples',
    'code_explanations',
    'common_mistakes',
    'real_world_applications',
    'knowledge_checks',
    'practical_exercises',
    'lesson_challenge',
    'lesson_summary',
    'key_takeaways',
  ]

  const parts = []

  for (const field of fields) {
    const value = localizedValue(lesson, field, language)
    if (value === null || value === undefined || value === '') continue

    const formatted =
      typeof value === 'string' ? value : JSON.stringify(value)

    parts.push(`${field.replaceAll('_', ' ')}:\n${formatted}`)
  }

  return parts.join('\n\n').slice(0, MAX_CONTEXT_LENGTH)
}

export default async function handler(request) {
  if (request.method !== 'POST') {
    return json({ error: 'Method not allowed.' }, 405)
  }

  const apiKey = process.env.AI_API_KEY
  const supabaseUrl =
    process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL
  const anonKey =
    process.env.SUPABASE_ANON_KEY || process.env.VITE_SUPABASE_ANON_KEY

  if (!apiKey || !supabaseUrl || !anonKey) {
    return json({
      code: 'AI_NOT_CONFIGURED',
      error: 'The AI Tutor is not configured on the server.',
    }, 503)
  }

  const authorization = request.headers.get('authorization') || ''
  const token = authorization.startsWith('Bearer ')
    ? authorization.slice(7)
    : ''

  if (!token) {
    return json({ error: 'Sign in to use the AI Tutor.' }, 401)
  }

  let body

  try {
    body = await request.json()
  } catch {
    return json({ error: 'Invalid request body.' }, 400)
  }

  const {
    question,
    language = 'en',
    courseId,
    lessonId,
  } = body || {}

  if (
    typeof question !== 'string' ||
    !question.trim() ||
    question.length > MAX_QUESTION_LENGTH
  ) {
    return json({
      error: `Question must be between 1 and ${MAX_QUESTION_LENGTH} characters.`,
    }, 400)
  }

  if (
    typeof courseId !== 'string' ||
    !courseId ||
    typeof lessonId !== 'string' ||
    !lessonId
  ) {
    return json({ error: 'Course ID and lesson ID are required.' }, 400)
  }

  const responseLanguage = language === 'rw' ? 'Kinyarwanda' : 'English'

  const supabase = createClient(supabaseUrl, anonKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
    global: {
      headers: {
        Authorization: `Bearer ${token}`,
      },
    },
  })

  let user

  try {
    const { data, error } = await supabase.auth.getUser(token)

    if (error || !data.user) {
      return json({
        error: 'Your session is invalid or expired. Please sign in again.',
      }, 401)
    }

    user = data.user
  } catch {
    return json({ error: 'Unable to verify your account.' }, 502)
  }

  // Confirm that the course exists and is published.
  const { data: course, error: courseError } = await supabase
    .from('courses')
    .select('id,title,title_rw,description,description_rw,published')
    .eq('id', courseId)
    .maybeSingle()

  if (courseError) {
    return json({ error: 'Unable to load this course.' }, 502)
  }

  if (!course || !course.published) {
    return json({ error: 'This course is not available.' }, 404)
  }

  // Confirm that the lesson belongs to the requested course.
  const { data: lesson, error: lessonError } = await supabase
    .from('lessons')
    .select('*')
    .eq('id', lessonId)
    .eq('course_id', courseId)
    .maybeSingle()

  if (lessonError) {
    return json({ error: 'Unable to load this lesson.' }, 502)
  }

  if (!lesson) {
    return json({ error: 'Lesson not found in this course.' }, 404)
  }

  // Only enrolled students (or administrators allowed by RLS) may use it.
  const { data: enrollment, error: enrollmentError } = await supabase
    .from('enrollments')
    .select('id')
    .eq('student_id', user.id)
    .eq('course_id', courseId)
    .maybeSingle()

  if (enrollmentError) {
    return json({ error: 'Unable to verify course enrollment.' }, 502)
  }

  if (!enrollment) {
    return json({
      error: 'You must enroll in this course before using its AI Tutor.',
    }, 403)
  }

  const lessonContext = buildLessonContext(lesson, responseLanguage === 'Kinyarwanda' ? 'rw' : 'en')

  const courseTitle = localizedValue(course, 'title', language)
  const lessonTitle = localizedValue(lesson, 'title', language)

  if (!lessonContext.trim()) {
    return json({
      error: 'This lesson does not have enough learning content for the AI Tutor yet.',
    }, 422)
  }

  let upstream

  try {
    upstream = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${apiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model: 'gpt-4o-mini',
        temperature: 0.4,
        max_tokens: 800,
        messages: [
          {
            role: 'system',
            content: `You are Smart Academy's educational tutor.
Teach the student clearly and patiently.
Answer in ${responseLanguage}.
Use simple explanations, practical examples, and step-by-step guidance.
Base your answers primarily on the supplied lesson content.
If the student asks something outside the lesson, explain that it is outside the current lesson and offer a brief general explanation when useful.
Never claim that information is in the lesson when it is not.
Course: ${courseTitle}
Lesson: ${lessonTitle}

LESSON CONTENT:
${lessonContext}`,
          },
          {
            role: 'user',
            content: question.trim(),
          },
        ],
      }),
    })
  } catch {
    return json({ error: 'The AI Tutor service is temporarily unavailable.' }, 502)
  }

  if (!upstream.ok) {
    return json({ error: 'The AI Tutor could not complete this request.' }, 502)
  }

  let result

  try {
    result = await upstream.json()
  } catch {
    return json({ error: 'The AI Tutor returned an invalid response.' }, 502)
  }

  const answer = result.choices?.[0]?.message?.content

  if (typeof answer !== 'string' || !answer.trim()) {
    return json({ error: 'The AI Tutor returned no answer.' }, 502)
  }

  return json({ answer: answer.trim() })
}

export const config = {
  path: '/api/tutor',
  method: ['POST'],
}
