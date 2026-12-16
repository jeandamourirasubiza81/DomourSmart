import {
  ArrowLeft,
  ArrowRight,
  BadgeCheck,
  BookOpen,
  Clock3,
  PlayCircle,
  ShieldCheck,
} from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router-dom'
import toast from 'react-hot-toast'
import LessonCard from '../components/LessonCard'
import QuizCard from '../components/QuizCard'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'
import {
  getCourse,
  getLessonProgress,
  enrollInCourse,
} from '../services/courseService'
import { supabaseConfigured } from '../services/supabase'
import { isLessonUnlocked } from '../utils/learningProgress'

function ProjectList({ title, items }) {
  if (!Array.isArray(items) || !items.length) return null
  return (
    <div className="project-details">
      <strong>{title}</strong>
      <ul>
        {items.map((item, index) => (
          <li key={index}>
            {typeof item === 'string'
              ? item
              : `${item.criterion || item.title || ''}${
                  item.weight ? ` (${item.weight}%)` : ''
                }${item.prompt ? `: ${item.prompt}` : ''}`}
          </li>
        ))}
      </ul>
    </div>
  )
}

export default function CourseDetails() {
  const { id } = useParams()
  const { t, language } = useLanguage()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [course, setCourse] = useState(null)
  const [loading, setLoading] = useState(true)
  const [enrolling, setEnrolling] = useState(false)
  const [completed, setCompleted] = useState(new Set())

  useEffect(() => {
    let active = true
    setLoading(true)
    setCompleted(new Set())

    const load = async () => {
      const row = await getCourse(id, language)
      if (!active) return
      setCourse(row)
      if (user && supabaseConfigured && row?.lessons?.length) {
        const lessonIds = row.lessons
          .map((lesson) => lesson.id)
          .filter(Boolean)
        if (lessonIds.length) {
          const doneIds = await getLessonProgress(user.id, lessonIds)
          if (active) {
            setCompleted(new Set(Array.from(doneIds || []).map(String)))
          }
        }
      }
    }

    load()
      .catch((error) => toast.error(error.message || t('error')))
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => {
      active = false
    }
  }, [id, language, user, t])

  const enroll = async () => {
    if (!user) {
      if (!supabaseConfigured) {
        toast.error(t('setupRequired'))
        return
      }
      navigate('/login')
      return
    }
    if (!supabaseConfigured) return
    setEnrolling(true)
    try {
      await enrollInCourse(id)
      toast.success(t('enroll'))
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setEnrolling(false)
    }
  }

  if (loading) return <div className="route-loading">{t('loading')}</div>

  if (!course) {
    return (
      <div className="container page-main">
        <h1>
          {supabaseConfigured ? t('courseNotFound') : t('navCourses')}
        </h1>
        <p className="page-subtitle">
          {supabaseConfigured ? t('courseNotFound') : t('setupRequired')}
        </p>
        <Link to="/courses">{t('backToCourses')}</Link>
      </div>
    )
  }

  const lessons = (course.lessons || []).map((lesson, index) =>
    typeof lesson === 'string'
      ? { title: lesson, id: String(index + 1) }
      : { ...lesson, id: lesson.id != null ? String(lesson.id) : String(index + 1) }
  )

  const sections = course.sections || []
  const completedCount = lessons.filter((item) =>
    completed.has(String(item.id))
  ).length

  return (
    <main className="page-main course-detail-page">
      <div className="container">
        <Link className="back-link" to="/courses">
          <ArrowLeft size={16} /> {t('backToCourses')}
        </Link>

        <div className="course-detail-grid">
          <div className="course-detail-main">
            <div className={`detail-hero theme-${course.color || 'violet'}`}>
              <span className="detail-category">{course.category}</span>
              <div className="detail-art-mark">
                <PlayCircle size={54} strokeWidth={1.3} />
              </div>
              <span className="detail-level">
                {t(course.level?.toLowerCase()) || course.level}
              </span>
            </div>

            <span className="eyebrow">{course.category.toUpperCase()}</span>
            <h1 className="page-title detail-title">{course.title}</h1>
            <p className="detail-description">{course.description}</p>

            <div className="detail-stats">
              <span>
                <BookOpen size={17} /> {lessons.length || course.lessonsCount}{' '}
                {t('lessons')}
              </span>
              <span>
                <Clock3 size={17} /> {course.duration}
              </span>
            </div>

            <section className="detail-section">
              <h2>{t('whatYouLearn')}</h2>
              <div className="learn-points">
                <span>
                  <BadgeCheck size={17} /> {t('learnPointSkills')}
                </span>
                <span>
                  <BadgeCheck size={17} /> {t('learnPointPractice')}
                </span>
                <span>
                  <BadgeCheck size={17} /> {t('learnPointAssessment')}
                </span>
              </div>
            </section>

            <section className="detail-section">
              <h2>
                {t('courseContent')}{' '}
                <small>
                  {lessons.length} {t('lessons')}
                </small>
              </h2>

              {sections.length ? (
                (course.levels || []).map((level) => {
                  if (!level.sections?.length) return null
                  return (
                    <div className="course-level" key={level.name}>
                      <h3 className="course-level-heading">{level.name}</h3>
                      {level.sections.map((section) => (
                        <div className="course-section" key={section.id}>
                          <div className="course-section-heading">
                            <h4>{section.title}</h4>
                            {section.description && <p>{section.description}</p>}
                          </div>
                          <div className="lesson-list">
                            {(section.lessons || []).map((lesson) => {
                              const normalizedId =
                                lesson.id != null ? String(lesson.id) : ''
                              const lessonIndex = lessons.findIndex(
                                (item) => String(item.id) === normalizedId
                              )
                              const safeIndex =
                                lessonIndex >= 0 ? lessonIndex : 0
                              return (
                                <LessonCard
                                  key={lesson.id || safeIndex}
                                  lesson={{ ...lesson, id: normalizedId }}
                                  index={safeIndex}
                                  courseId={course.id}
                                  done={completed.has(normalizedId)}
                                  locked={
                                    !isLessonUnlocked(
                                      lessons,
                                      completed,
                                      safeIndex
                                    )
                                  }
                                />
                              )
                            })}
                          </div>
                          {section.quiz && (
                            <div className="section-quiz">
                              <span className="eyebrow">
                                {t('sectionQuiz')}
                              </span>
                              <QuizCard
                                quiz={section.quiz}
                                courseId={course.id}
                              />
                            </div>
                          )}
                          {(section.project_title || section.project_brief) && (
                            <article className="module-project card">
                              <span className="eyebrow">
                                Practical project
                              </span>
                              <h5>{section.project_title}</h5>
                              <p>{section.project_brief}</p>
                              <ProjectList
                                title="Requirements"
                                items={section.project_requirements}
                              />
                              <ProjectList
                                title="Project steps"
                                items={section.project_steps}
                              />
                              <ProjectList
                                title="Expected outcomes"
                                items={section.project_outcomes}
                              />
                              <ProjectList
                                title="Assessment rubric"
                                items={section.project_rubric}
                              />
                            </article>
                          )}
                        </div>
                      ))}
                      {level.assessment && (
                        <div className="section-quiz final-quiz">
                          <span className="eyebrow">
                            {level.name} level assessment
                          </span>
                          <QuizCard
                            quiz={level.assessment}
                            courseId={course.id}
                          />
                        </div>
                      )}
                    </div>
                  )
                })
              ) : (
                <div className="lesson-list">
                  {lessons.map((lesson, index) => (
                    <LessonCard
                      key={lesson.id || index}
                      lesson={lesson}
                      index={index}
                      courseId={course.id}
                      done={completed.has(String(lesson.id))}
                      locked={
                        !isLessonUnlocked(lessons, completed, index)
                      }
                    />
                  ))}
                </div>
              )}

              {!sections.length && course.finalQuiz && (
                <div className="section-quiz final-quiz">
                  <span className="eyebrow">{t('finalAssessment')}</span>
                  <QuizCard quiz={course.finalQuiz} courseId={course.id} />
                </div>
              )}
            </section>
          </div>

          <aside className="course-enroll-card card">
            <div className={`enroll-art theme-${course.color || 'violet'}`}>
              <div className="enroll-art-glyph">
                {(course.categoryKey || course.category) === 'Programming'
                  ? '</>'
                  : '✦'}
              </div>
              <span>{t('learnAtYourPace')}</span>
            </div>
            <div className="enroll-card-content">
              <div className="instructor-row">
                <span className="instructor-avatar">
                  {course.instructor?.charAt(0)}
                </span>
                <div>
                  <small>{t('instructor')}</small>
                  <strong>{course.instructor}</strong>
                </div>
              </div>
              <div className="enroll-divider" />
              <div className="enroll-detail">
                <span>
                  <Clock3 size={16} /> {t('duration')}
                </span>
                <strong>{course.duration}</strong>
              </div>
              <div className="enroll-detail">
                <span>
                  <BookOpen size={16} /> {t('courseContent')}
                </span>
                <strong>
                  {completedCount}/{lessons.length} {t('lessons')}
                </strong>
              </div>
              <button
                className="btn btn-primary enroll-button"
                disabled={enrolling}
                onClick={enroll}
              >
                {enrolling ? t('loading') : t('enroll')}{' '}
                <ArrowRight size={16} />
              </button>
              <div className="secure-note">
                <ShieldCheck size={15} /> {t('secureLearning')}
              </div>
            </div>
          </aside>
        </div>
      </div>
    </main>
  )
}
