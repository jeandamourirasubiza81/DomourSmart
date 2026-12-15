import { CheckCircle2, CirclePlay, LockKeyhole } from 'lucide-react'
import { Link } from 'react-router-dom'
import { useLanguage } from '../context/LanguageContext'

export default function LessonCard({ lesson, courseId, index, done, locked = false }) {
  const { t } = useLanguage()
  const Icon = done ? CheckCircle2 : locked ? LockKeyhole : CirclePlay
  const content = <>
    <span className="lesson-icon"><Icon size={18} /></span>
    <span className="lesson-row-title"><small>{t('lesson')} {String(index + 1).padStart(2, '0')}</small><strong>{lesson.title}</strong></span>
    <span className="lesson-duration">{lesson.duration_minutes || 8} {t('minutes')}</span>
  </>
  return locked
    ? <div className="lesson-row is-locked" aria-disabled="true">{content}</div>
    : <Link className={`lesson-row ${done ? 'is-done' : ''}`} to={`/courses/${courseId}/lessons/${lesson.id || index + 1}`}>{content}</Link>
}
