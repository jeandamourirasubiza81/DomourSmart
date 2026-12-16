import {
  ArrowLeft,
  CheckCircle2,
  CircleHelp,
  FileQuestion,
  LockKeyhole,
} from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import toast from 'react-hot-toast'
import { useLanguage } from '../context/LanguageContext'
import { getCourseQuiz, submitQuiz } from '../services/quizService'
import { supabaseConfigured } from '../services/supabase'

export default function Quiz() {
  const { courseId, quizId } = useParams()
  const { t, language } = useLanguage()
  const [quiz, setQuiz] = useState(null)
  const [answers, setAnswers] = useState({})
  const [practicalAnswers, setPracticalAnswers] = useState([])
  const [result, setResult] = useState(null)
  const [loading, setLoading] = useState(true)
  const [busy, setBusy] = useState(false)

  useEffect(() => {
    if (!supabaseConfigured) {
      setLoading(false)
      return
    }
    let active = true
    setLoading(true)
    setResult(null)
    setAnswers({})
    setPracticalAnswers([])

    getCourseQuiz(courseId, quizId, language)
      .then((row) => {
        if (active) setQuiz(row || null)
      })
      .catch((error) => {
        if (active) toast.error(error.message || t('error'))
      })
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => {
      active = false
    }
  }, [courseId, quizId, language, t])

  const questions = Array.isArray(quiz?.questions) ? quiz.questions : []
  const practicalTasks = Array.isArray(quiz?.practical_tasks)
    ? quiz.practical_tasks
    : []

  const submit = async (event) => {
    event.preventDefault()
    if (Object.keys(answers).length !== questions.length) {
      toast.error(t('answerEveryQuestion'))
      return
    }
    if (practicalTasks.some((_, index) => !practicalAnswers[index]?.trim())) {
      toast.error('Complete every practical task response before submitting.')
      return
    }
    setBusy(true)
    try {
      const submittedAnswers = practicalTasks.length
        ? { ...answers, practical: practicalAnswers }
        : answers
      const data = await submitQuiz(quiz.id, submittedAnswers, language)
      setResult(data)
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const retry = () => {
    setAnswers({})
    setPracticalAnswers([])
    setResult(null)
  }

  if (loading) {
    return <div className="route-loading">{t('loading')}</div>
  }

  if (!supabaseConfigured) {
    return (
      <main className="page-main">
        <div className="container">
          <div className="quiz-empty card">
            <span className="quiz-empty-icon">
              <LockKeyhole size={24} />
            </span>
            <h1>{t('takeQuiz')}</h1>
            <p>{t('setupRequired')}</p>
            <Link className="btn btn-primary" to={`/courses/${courseId}`}>
              {t('backToCourses')}
            </Link>
          </div>
        </div>
      </main>
    )
  }

  if (!quiz || (!questions.length && !practicalTasks.length)) {
    return (
      <main className="page-main">
        <div className="container">
          <div className="quiz-empty card">
            <span className="quiz-empty-icon">
              <FileQuestion size={24} />
            </span>
            <h1>{quiz?.title || t('takeQuiz')}</h1>
            <p>
              {quiz
                ? `${t('enrollToTakeQuiz')} If you already completed the lessons, check that questions have been added to this quiz.`
                : t('quizUnavailable')}
            </p>
            <Link className="btn btn-outline" to={`/courses/${courseId}`}>
              {t('backToCourses')}
            </Link>
          </div>
        </div>
      </main>
    )
  }

  const level =
    typeof quiz.level === 'string' && quiz.level.trim()
      ? quiz.level.trim()
      : null

  const assessmentName =
    quiz.is_final && (!level || level === 'Advanced')
      ? t('finalAssessment')
      : level
      ? `${level} level assessment`
      : t('sectionQuiz')

  return (
    <main className="page-main quiz-page">
      <div className="container quiz-container">
        <Link className="back-link" to={`/courses/${courseId}`}>
          <ArrowLeft size={16} /> {t('backToCourses')}
        </Link>

        <div className="quiz-head">
          <span className="eyebrow">
            <CircleHelp size={15} /> {assessmentName}
          </span>
          <h1 className="page-title">{quiz.title}</h1>
          <p>
            {questions.length} {t('questions')} · {t('passMark')}{' '}
            {quiz.passing_score}%
          </p>
        </div>

        {result ? (
          <div
            className={`quiz-result card ${
              result.passed ? 'result-passed' : 'result-failed'
            }`}
          >
            <span className="result-icon">
              {result.passed ? (
                <CheckCircle2 size={30} />
              ) : (
                <CircleHelp size={30} />
              )}
            </span>
            <span className="eyebrow">
              {result.passed ? t('approved') : t('keepPracticing')}
            </span>
            <h2>
              {t('yourScore')}: {result.score}%
            </h2>
            <p>
              {result.passed
                ? t('congratulations')
                : `${t('passMark')}: ${quiz.passing_score}%. ${t(
                    'keepPracticing'
                  )}`}
            </p>
            {result.practical_submitted > 0 && (
              <p>
                {result.practical_submitted} practical response(s) saved with
                this attempt. Practical work is not included in the automatic
                score.
              </p>
            )}
            <div className="quiz-feedback">
              {(result.feedback || []).map((item) => {
                const question = questions.find(
                  (entry) => entry.id === item.question_id
                )
                if (!question) return null
                return (
                  <article
                    className={`quiz-feedback-item ${
                      item.is_correct ? 'is-correct' : 'is-incorrect'
                    }`}
                    key={item.question_id}
                  >
                    <strong>{question.prompt}</strong>
                    <span>
                      {t('correctAnswer')}:{' '}
                      {question.options?.[item.correct_option]}
                    </span>
                    {item.explanation && (
                      <p>
                        <b>{t('explanation')}:</b> {item.explanation}
                      </p>
                    )}
                  </article>
                )
              })}
            </div>
            <div className="quiz-result-actions">
              {!result.passed && (
                <button
                  className="btn btn-outline"
                  type="button"
                  onClick={retry}
                >
                  {t('retryQuiz')}
                </button>
              )}
              <Link className="btn btn-primary" to={`/courses/${courseId}`}>
                {t('backToCourses')}
              </Link>
            </div>
          </div>
        ) : (
          <form className="quiz-form" onSubmit={submit}>
            {practicalTasks.map((task, index) => (
              <section
                className="question-card card practical-task"
                key={`practical-${index}`}
              >
                <h2>{task.title || `Practical task ${index + 1}`}</h2>
                <p>{task.prompt}</p>
                {task.submission_guidance && (
                  <small>{task.submission_guidance}</small>
                )}
                <label className="field">
                  Your response
                  <textarea
                    className="form-control"
                    rows="5"
                    required
                    value={practicalAnswers[index] || ''}
                    onChange={(event) =>
                      setPracticalAnswers((previous) => {
                        const next = [...previous]
                        next[index] = event.target.value
                        return next
                      })
                    }
                  />
                </label>
              </section>
            ))}

            {questions.map((question, index) => (
              <fieldset className="question-card card" key={question.id}>
                <legend>
                  <span>{String(index + 1).padStart(2, '0')}</span>
                  {question.prompt}
                </legend>
                <div className="question-options">
                  {(question.options || []).map((option, optionIndex) => (
                    <label
                      key={optionIndex}
                      className={`answer-option ${
                        answers[question.id] === optionIndex ? 'selected' : ''
                      }`}
                    >
                      <input
                        type="radio"
                        name={question.id}
                        value={optionIndex}
                        checked={answers[question.id] === optionIndex}
                        onChange={() =>
                          setAnswers((previous) => ({
                            ...previous,
                            [question.id]: optionIndex,
                          }))
                        }
                      />
                      <span className="answer-marker" />
                      {option}
                    </label>
                  ))}
                </div>
              </fieldset>
            ))}

            <button className="btn btn-primary quiz-submit" disabled={busy}>
              {busy ? t('loading') : t('quizSubmit')}
            </button>
          </form>
        )}
      </div>
    </main>
  )
}
