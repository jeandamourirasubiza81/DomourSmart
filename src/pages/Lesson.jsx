import {
  ArrowLeft,
  ArrowRight,
  CheckCircle2,
  CircleCheck,
  CirclePlay,
  FileQuestion,
  LockKeyhole,
} from 'lucide-react'
import { useEffect, useMemo, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import toast from 'react-hot-toast'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'
import {
  getCourse,
  getLessonProgress,
  setLessonComplete,
} from '../services/courseService'
import { supabaseConfigured } from '../services/supabase'
import ProgressBar from '../components/ProgressBar'
import AiTutor from '../components/AiTutor'
import { isLessonUnlocked } from '../utils/learningProgress'

function LessonContent({ content }) {
  if (!content || typeof content !== 'string') return null

  const lines = content.replace(/\r\n/g, '\n').split('\n')
  const blocks = []
  let i = 0

  while (i < lines.length) {
    const trimmed = lines[i].trim()

    if (!trimmed) {
      i += 1
      continue
    }

    if (trimmed.startsWith('```')) {
      const codeLines = []
      i += 1
      while (i < lines.length && !lines[i].trim().startsWith('```')) {
        codeLines.push(lines[i])
        i += 1
      }
      if (i < lines.length && lines[i].trim().startsWith('```')) {
        i += 1
      }
      blocks.push(
        <pre key={`code-${i}`} className="lesson-code">
          <code>{codeLines.join('\n')}</code>
        </pre>
      )
      continue
    }

    const headingMatch = trimmed.match(/^##\s+(.+)/)
    if (headingMatch) {
      blocks.push(<h2 key={`h2-${i}`}>{headingMatch[1].trim()}</h2>)
      i += 1
      continue
    }

    if (/^[-*]\s+/.test(trimmed)) {
      const items = []
      while (i < lines.length && /^[-*]\s+/.test(lines[i].trim())) {
        items.push(lines[i].trim().replace(/^[-*]\s+/, ''))
        i += 1
      }
      blocks.push(
        <ul key={`ul-${i}`}>
          {items.map((item, idx) => (
            <li key={idx}>{item}</li>
          ))}
        </ul>
      )
      continue
    }

    if (/^\d+\.\s+/.test(trimmed)) {
      const items = []
      while (i < lines.length && /^\d+\.\s+/.test(lines[i].trim())) {
        items.push(lines[i].trim().replace(/^\d+\.\s+/, ''))
        i += 1
      }
      blocks.push(
        <ol key={`ol-${i}`}>
          {items.map((item, idx) => (
            <li key={idx}>{item}</li>
          ))}
        </ol>
      )
      continue
    }

    const paraLines = []
    while (
      i < lines.length &&
      lines[i].trim() &&
      !/^##\s+/.test(lines[i].trim()) &&
      !/^[-*]\s+/.test(lines[i].trim()) &&
      !/^\d+\.\s+/.test(lines[i].trim()) &&
      !lines[i].trim().startsWith('```')
    ) {
      paraLines.push(lines[i].trim())
      i += 1
    }

    blocks.push(<p key={`p-${i}`}>{paraLines.join(' ')}</p>)
  }

  return <div className="lesson-body">{blocks}</div>
}

function LessonList({ title, items, ordered = false }) {
  if (!Array.isArray(items) || !items.length) return null
  const List = ordered ? 'ol' : 'ul'
  return (
    <section className="lesson-resource-block">
      <h2>{title}</h2>
      <List>
        {items.map((item, index) => (
          <li key={index}>
            {typeof item === 'string' ? (
              item
            ) : item.term ? (
              <>
                <strong>{item.term}:</strong> {item.definition}
              </>
            ) : item.question ? (
              <>
                <strong>{item.question}</strong>
                {item.answer && <p>{item.answer}</p>}
              </>
            ) : item.line_number ? (
              <>
                <code>
                  Line {item.line_number}: {item.code}
                </code>
                <p>{item.explanation}</p>
              </>
            ) : item.scenario ? (
              <>
                <strong>{item.scenario}</strong>
                <p>{item.approach}</p>
              </>
            ) : item.title ? (
              <>
                <strong>{item.title}</strong>
                {item.prompt && <p>{item.prompt}</p>}
                {item.approach && <p>{item.approach}</p>}
              </>
            ) : item.label ? (
              <a href={item.url} target="_blank" rel="noreferrer">
                {item.label}
              </a>
            ) : (
              JSON.stringify(item)
            )}
          </li>
        ))}
      </List>
    </section>
  )
}

export default function Lesson() {
  const { courseId, lessonId } = useParams()
  const { t, language } = useLanguage()
  const { user } = useAuth()
  const [course, setCourse] = useState(null)
  const [completed, setCompleted] = useState(new Set())
  const [busy, setBusy] = useState(false)
  const [progressLoading, setProgressLoading] = useState(true)

  useEffect(() => {
    let active = true
    setProgressLoading(true)
    const load = async () => {
      const row = await getCourse(courseId, language)
      if (!active) return
      setCourse(row)
      if (user && supabaseConfigured && row?.lessons?.length) {
        const ids = row.lessons.map((lesson) => lesson.id).filter(Boolean)
        if (ids.length) {
          const doneIds = await getLessonProgress(user.id, ids)
          if (active) {
            setCompleted(new Set(Array.from(doneIds || []).map(String)))
          }
        } else if (active) {
          setCompleted(new Set())
        }
      } else if (active) {
        setCompleted(new Set())
      }
    }
    load()
      .catch((error) => toast.error(error.message || t('error')))
      .finally(() => {
        if (active) setProgressLoading(false)
      })
    return () => {
      active = false
    }
  }, [courseId, user, language, t])

  const lessons = useMemo(
    () =>
      (course?.lessons || []).map((lesson, index) =>
        typeof lesson === 'string'
          ? {
              id: String(index + 1),
              title: lesson,
              content: `In this lesson, you will learn the fundamentals of ${lesson.toLowerCase()}. Work through the examples, then try the short practice exercise before moving on.`,
            }
          : {
              ...lesson,
              id: lesson.id != null ? String(lesson.id) : String(index + 1),
            }
      ),
    [course]
  )

  const lesson =
    lessons.find((item) => String(item.id) === String(lessonId)) ||
    lessons[Number(lessonId) - 1]
  const index = lessons.indexOf(lesson)
  const lessonUnlocked = isLessonUnlocked(lessons, completed, index)

  const courseCompletedCount = useMemo(
    () => lessons.filter((item) => completed.has(String(item.id))).length,
    [lessons, completed]
  )

  const allLessonsCompleted =
    lessons.length > 0 && courseCompletedCount === lessons.length

  const markComplete = async () => {
    if (!user || !supabaseConfigured || !lesson?.id) {
      toast.error(t('setupRequired'))
      return
    }
    setBusy(true)
    try {
      await setLessonComplete(lesson.id)
      setCompleted((previous) => {
        const next = new Set(previous)
        next.add(String(lesson.id))
        return next
      })
      toast.success(t('completed'))
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  if (!course || progressLoading) {
    return <div className="route-loading">{t('loading')}</div>
  }
  if (!lesson) {
    return (
      <div className="container page-main">
        <h1>{t('courseNotFound')}</h1>
      </div>
    )
  }
  if (!lessonUnlocked) {
    return (
      <main className="page-main">
        <div className="container">
          <div className="card empty-state">
            <h1>{t('lessonLocked')}</h1>
            <p>{t('completePreviousLesson')}</p>
            <Link className="btn btn-outline" to={`/courses/${course.id}`}>
              {t('backToCourses')}
            </Link>
          </div>
        </div>
      </main>
    )
  }

  return (
    <main className="page-main lesson-page">
      <div className="container lesson-layout">
        <section className="lesson-main">
          <Link className="back-link" to={`/courses/${course.id}`}>
            <ArrowLeft size={16} /> {course.title}
          </Link>
          <div className="lesson-player">
            <div className="player-shape shape-a" />
            <div className="player-shape shape-b" />
            <CirclePlay size={66} strokeWidth={1.3} />
            <span>
              {lesson.video_url ? 'Video lesson' : 'Lesson reading'}
            </span>
            <small>
              {lesson.video_url
                ? 'Your lesson video is ready'
                : 'Learn at your own pace'}
            </small>
          </div>
          <div className="lesson-main-heading">
            <span className="eyebrow">
              {t('lesson')} {String(index + 1).padStart(2, '0')} /{' '}
              {lessons.length}
            </span>
            <h1 className="page-title">{lesson.title}</h1>
            {lesson.introduction && (
              <p className="lesson-introduction">{lesson.introduction}</p>
            )}
            {lesson.definition && (
              <section className="lesson-resource-block">
                <h2>Definition</h2>
                <p>{lesson.definition}</p>
              </section>
            )}
            {lesson.importance && (
              <section className="lesson-resource-block">
                <h2>Why this topic matters</h2>
                <p>{lesson.importance}</p>
              </section>
            )}
            <LessonContent
              content={
                lesson.content ||
                'Explore the key ideas in this lesson, then apply what you have learned in the guided practice. Take notes, revisit examples, and work through each step at your own pace.'
              }
            />
            {Array.isArray(lesson.learning_objectives) &&
              lesson.learning_objectives.length > 0 && (
                <section className="lesson-resource-block">
                  <h2>Learning objectives</h2>
                  <ul>
                    {lesson.learning_objectives.map((objective, itemIndex) => (
                      <li key={itemIndex}>{objective}</li>
                    ))}
                  </ul>
                </section>
              )}
            <LessonList title="Prerequisites" items={lesson.prerequisites} />
            <LessonList title="Key terms" items={lesson.key_terms} />
            <LessonList title="Worked examples" items={lesson.worked_examples} />
            <LessonList
              title="Step-by-step practice"
              items={lesson.step_by_step}
              ordered
            />
            {Array.isArray(lesson.code_examples) &&
              lesson.code_examples.map((example, itemIndex) => (
                <section
                  className="lesson-resource-block"
                  key={`example-${itemIndex}`}
                >
                  <h2>{example.label || 'Code example'}</h2>
                  <pre className="lesson-code">
                    <code>{example.code}</code>
                  </pre>
                </section>
              ))}
            <LessonList
              title="Code walkthrough"
              items={lesson.code_explanations}
            />
            <LessonList
              title="Common mistakes to avoid"
              items={lesson.common_mistakes}
            />
            <LessonList
              title="Real-world applications"
              items={lesson.real_world_applications}
            />
            <LessonList
              title="Knowledge checks"
              items={lesson.knowledge_checks}
            />
            {Array.isArray(lesson.practical_exercises) &&
              lesson.practical_exercises.length > 0 && (
                <section className="lesson-resource-block">
                  <h2>Practical exercises</h2>
                  <ol>
                    {lesson.practical_exercises.map((exercise, itemIndex) => (
                      <li key={itemIndex}>
                        {typeof exercise === 'string'
                          ? exercise
                          : exercise.prompt}
                      </li>
                    ))}
                  </ol>
                </section>
              )}
            {lesson.lesson_challenge && (
              <section className="lesson-resource-block">
                <h2>Lesson challenge</h2>
                <p>{lesson.lesson_challenge}</p>
              </section>
            )}
            {lesson.lesson_summary && (
              <section className="lesson-resource-block">
                <h2>Lesson summary</h2>
                <p>{lesson.lesson_summary}</p>
              </section>
            )}
            <LessonList title="Key takeaways" items={lesson.key_takeaways} />
            <LessonList
              title="Additional resources"
              items={lesson.additional_resources}
            />
            {lesson.video_url && (
              <div className="video-embed">
                <iframe
                  src={lesson.video_url}
                  title={lesson.title}
                  allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
                  allowFullScreen
                />
              </div>
            )}
            {lesson.resource_url && (
              <a
                className="resource-link"
                href={lesson.resource_url}
                target="_blank"
                rel="noreferrer"
              >
                Download lesson resource <ArrowRight size={15} />
              </a>
            )}
          </div>
          <AiTutor course={course} lesson={lesson} />
          <div className="lesson-actions">
            {index > 0 && (
              <Link
                className="btn btn-outline"
                to={`/courses/${course.id}/lessons/${lessons[index - 1].id}`}
              >
                <ArrowLeft size={16} /> Previous lesson
              </Link>
            )}
            <button
              className={`btn ${
                completed.has(lesson.id) ? 'btn-quiet' : 'btn-primary'
              }`}
              disabled={busy || completed.has(lesson.id)}
              onClick={markComplete}
            >
              {completed.has(lesson.id) ? (
                <>
                  <CheckCircle2 size={17} /> {t('completed')}
                </>
              ) : (
                <>
                  <CircleCheck size={17} />{' '}
                  {busy ? t('loading') : t('markComplete')}
                </>
              )}
            </button>
            {index < lessons.length - 1 ? (
              completed.has(lesson.id) ? (
                <Link
                  className="btn btn-outline"
                  to={`/courses/${course.id}/lessons/${lessons[index + 1].id}`}
                >
                  {t('continueLearning')} <ArrowRight size={16} />
                </Link>
              ) : (
                <button className="btn btn-outline" type="button" disabled>
                  {t('completePreviousLesson')}
                </button>
              )
            ) : (
              course.finalQuiz &&
              allLessonsCompleted && (
                <Link
                  className="btn btn-primary"
                  to={`/courses/${course.id}/quiz/${course.finalQuiz.id}`}
                >
                  <FileQuestion size={16} /> {t('finalAssessment')}
                </Link>
              )
            )}
          </div>
        </section>
        <aside className="lesson-sidebar card">
          <div className="lesson-sidebar-top">
            <div>
              <span className="eyebrow">{t('courseContent')}</span>
              <h3>{course.title}</h3>
            </div>
            <ProgressBar
              value={Math.round(
                (courseCompletedCount / (lessons.length || 1)) * 100
              )}
              label={t('progress')}
            />
          </div>
          <div className="lesson-sidebar-list">
            {lessons.map((item, i) => {
              const unlocked = isLessonUnlocked(lessons, completed, i)
              const isDone = completed.has(item.id)
              const itemBody = (
                <>
                  <span className="lesson-nav-icon">
                    {isDone ? (
                      <CheckCircle2 size={17} />
                    ) : unlocked ? (
                      <CirclePlay size={17} />
                    ) : (
                      <LockKeyhole size={15} />
                    )}
                  </span>
                  <span>
                    <small>
                      {t('lesson')} {i + 1}
                    </small>
                    <strong>{item.title}</strong>
                  </span>
                </>
              )
              return unlocked ? (
                <Link
                  key={item.id}
                  to={`/courses/${course.id}/lessons/${item.id}`}
                  className={`lesson-nav-item ${
                    item.id === lesson.id ? 'current' : ''
                  }`}
                >
                  {itemBody}
                </Link>
              ) : (
                <div
                  key={item.id}
                  className="lesson-nav-item is-locked"
                  aria-disabled="true"
                >
                  {itemBody}
                </div>
              )
            })}
          </div>
          {course.finalQuiz && (
            <Link
              className="quiz-cta"
              to={`/courses/${course.id}/quiz/${course.finalQuiz.id}`}
            >
              <FileQuestion size={18} />
              <span>
                <strong>{t('finalAssessment')}</strong>
                <small>{t('takeQuiz')}</small>
              </span>
              <ArrowRight size={16} />
            </Link>
          )}
        </aside>
      </div>
    </main>
  )
}
