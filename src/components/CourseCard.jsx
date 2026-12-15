import { ArrowUpRight, BookOpen, Clock3, Star } from 'lucide-react'
import { Link } from 'react-router-dom'
import { useLanguage } from '../context/LanguageContext'

const icons = { 'Web Development': '⌘', Programming: '⌘', 'AI & Technology': '✳', Business: '↗', 'Digital Marketing': '◉', English: '文', 'Computer Basics': '▣' }

export default function CourseCard({ course, progress, continueTo }) {
  const { t } = useLanguage()
  return <article className={`course-card card theme-${course.color || 'violet'}`}>
    <Link to={`/courses/${course.id}`} className="course-art" aria-label={`${t('viewCourse')}: ${course.title}`}>
      {course.thumbnail_url && <img className="course-thumbnail" src={course.thumbnail_url} alt="" />}
      <span className="course-art-icon">{icons[course.categoryKey || course.category] || '✦'}</span>
      <span className="art-dots">•••</span><span className="art-orbit orbit-one" /><span className="art-orbit orbit-two" />
      <span className="art-category">{course.category}</span>
    </Link>
    <div className="course-card-body">
      <div className="course-meta"><span className="level-label">{t(course.level?.toLowerCase()) || course.level}</span>{course.rating && <span className="rating"><Star size={13} fill="currentColor" /> {course.rating}</span>}</div>
      <Link to={`/courses/${course.id}`}><h3>{course.title}</h3></Link>
      <p className="course-desc">{course.description}</p>
      {progress !== undefined && <ProgressSummary progress={progress} />}
      {course.currentLevel && <small className="current-level-label">Current level · {course.currentLevel}</small>}
      {continueTo && <Link className="course-continue-link" to={continueTo}>{t('continueLearning')} <ArrowUpRight size={14} /></Link>}
      <div className="course-card-foot"><span><BookOpen size={15} /> {course.lessonsCount || course.lessons?.length || 0} {t('lessons')}</span><span><Clock3 size={15} /> {course.duration}</span><Link to={`/courses/${course.id}`} aria-label={t('viewCourse')}><ArrowUpRight size={17} /></Link></div>
    </div>
  </article>
}

function ProgressSummary({ progress, children }) {
  return <div className="course-card-progress"><div className="progress-track"><div className="progress-fill" style={{ width: `${progress}%` }} /></div><small>{progress}% complete {children}</small></div>
}
