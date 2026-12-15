import { ArrowRight, BadgeCheck, CircleHelp, FileQuestion } from 'lucide-react'
import { Link } from 'react-router-dom'
import { useLanguage } from '../context/LanguageContext'

export default function QuizCard({ quiz, courseId, attempt }) {
  const { t } = useLanguage()
  return <article className="quiz-card card">
    <span className="quiz-card-icon"><FileQuestion size={20} /></span>
    <div className="quiz-card-info"><strong>{quiz.title}</strong><small><CircleHelp size={13} /> {t('passMark')} {quiz.passing_score}%</small>
      {attempt && <span className={`quiz-attempt-label ${attempt.passed ? 'passed' : ''}`}><BadgeCheck size={13} /> {t('yourScore')}: {attempt.score}%</span>}
    </div>
    <Link to={`/courses/${courseId}/quiz/${quiz.id}`} className="btn btn-quiet btn-small">{t('takeQuiz')} <ArrowRight size={14} /></Link>
  </article>
}
