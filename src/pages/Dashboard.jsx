import { Award, BookOpen, CheckCircle2, Clock3, FileQuestion, ArrowRight, Bell, Sparkles } from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import CourseCard from '../components/CourseCard'
import Sidebar from '../components/Sidebar'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'
import { getStudentLearning, getStudentNotifications } from '../services/courseService'
import { getStudentAttempts } from '../services/quizService'
import { getMyCertificates } from '../services/certificateService'
import { supabaseConfigured } from '../services/supabase'
import { calculateCourseProgress } from '../utils/learningProgress'
import toast from 'react-hot-toast'

export default function Dashboard() {
  const { user, profile, configured } = useAuth()
  const { t, language } = useLanguage()
  const [learning, setLearning] = useState([])
  const [attempts, setAttempts] = useState([])
  const [certificates, setCertificates] = useState([])
  const [notifications, setNotifications] = useState([])
  const [loading, setLoading] = useState(configured)
  useEffect(() => {
    if (!configured || !user) { setLoading(false); return }
    let active = true
    Promise.all([getStudentLearning(user.id, language), getStudentAttempts(user.id, language), getMyCertificates(), getStudentNotifications(user.id)]).then(([courses, quizAttempts, certs, alerts]) => {
      if (!active) return
      setLearning(courses.map((item) => ({
        ...item,
        progress: calculateCourseProgress(item.completedCount, item.course?.lessons_count),
      })))
      setAttempts(quizAttempts); setCertificates(certs); setNotifications(alerts)
    }).catch((error) => toast.error(error.message || t('error'))).finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [configured, user, language, t])
  const displayName = profile?.full_name?.split(' ')[0] || user?.email?.split('@')[0] || 'Learner'
  const completedLessons = learning.reduce((sum, item) => sum + item.completedCount, 0)
  const stats = [
    { title: t('myLearning'), value: configured ? learning.length : '—', icon: BookOpen, color: 'violet' },
    { title: t('completedLessons'), value: configured ? completedLessons : '—', icon: CheckCircle2, color: 'green' },
    { title: t('learningHours'), value: '—', icon: Clock3, color: 'blue' },
    { title: t('certificates'), value: configured ? certificates.length : '—', icon: Award, color: 'orange' },
  ]
  const courses = configured ? learning.map((item) => ({
    ...item.course,
    lessonsCount: item.course?.lessons_count,
    continueLessonId: item.continueLessonId,
    currentLevel: item.levelProgress?.find((level) => !level.complete && level.lessonCount > 0)?.name || 'Advanced',
  })) : []
  return <main className="page-main dashboard-page"><div className="container dashboard-shell"><Sidebar /><div className="dashboard-body">
    {!configured && <div className="notice-banner"><span className="notice-dot" />{t('setupRequired')}</div>}
    <div className="dashboard-welcome"><div><span className="eyebrow">{t('dashboard')}</span><h1>{t('welcome')}, {displayName} <span className="wave">✦</span></h1><p>{t('welcomeFirstName')}</p></div><div className="welcome-date"><span className="welcome-date-dot" /> {configured ? 'Your learning space' : t('setupRequired')}</div></div>
    <div className="stats-grid">{stats.map(({ title, value, icon: Icon, color }) => <div className="stat-card card" key={title}><span className={`stat-icon ${color}`}><Icon size={20} /></span><div><small>{title}</small><strong>{loading ? '…' : value}</strong></div><span className="stat-trend">{configured ? 'LIVE' : '—'}</span></div>)}</div>
    <div className="dashboard-columns"><section className="dashboard-main-col"><div className="dashboard-section-heading"><div><h2>{t('continueLearning')}</h2><p>Pick up right where you left off.</p></div><Link to="/courses" className="text-link">{t('viewAll')} <ArrowRight size={15} /></Link></div>
      {courses.length ? <div className="dashboard-course-grid">{courses.slice(0, 2).map((course, index) => <CourseCard key={course.id} course={course} continueTo={course.continueLessonId ? `/courses/${course.id}/lessons/${course.continueLessonId}` : undefined} progress={configured ? learning[index]?.progress || 0 : learning[index]?.progress} />)}</div> : <div className="card empty-state">{t('noResults')} <Link className="text-link" to="/courses">{t('exploreCourses')}</Link></div>}
      <div className="dashboard-section-heading recent-heading"><div><h2>{t('quizResults')}</h2><p>Your most recent exam activity.</p></div><FileQuestion size={18} className="muted" /></div>
      {attempts.length ? <div className="attempt-list card">{attempts.slice(0, 4).map((attempt) => <div key={attempt.id} className="attempt-row"><span className={`attempt-badge ${attempt.passed ? 'passed' : 'failed'}`}>{attempt.passed ? 'PASS' : 'RETRY'}</span><span className="attempt-name">{attempt.quizzes?.title}<small>{attempt.quizzes?.courses?.title} · {attempt.quizzes?.level}</small></span><strong>{attempt.score}%</strong></div>)}</div> : <div className="dashboard-empty card"><FileQuestion size={19} /><span>{configured ? t('noResults') : t('setupRequired')}</span></div>}
    </section><aside className="dashboard-side-col"><section className="activity-card card"><div className="dashboard-section-heading"><div><h2>{t('learningHours')}</h2><p>Last 7 days</p></div><span className="activity-dot"><span /> LIVE</span></div><div className="no-activity-chart">Learning-time tracking is not enabled for this account yet.</div></section>
    <section className="notifications-card card"><div className="dashboard-section-heading"><div><h2>{t('recentActivity')}</h2></div><Bell size={17} className="muted" /></div>{configured && notifications.length ? notifications.map((item) => <div className="notification-row" key={item.id}><span className="notification-icon purple"><Sparkles size={16} /></span><div><strong>{item.title}</strong><small>{item.message}</small></div><span className="notification-time">{new Date(item.created_at).toLocaleDateString()}</span></div>) : <div className="no-notifications">{configured ? t('noResults') : t('setupRequired')}</div>}</section>
      <Link to="/certificates" className="certificate-mini"><span className="certificate-mini-icon"><Award size={20} /></span><span><strong>{t('myCertificates')}</strong><small>View your earned certificates</small></span><ArrowRight size={16} /></Link>
    </aside></div>
  </div></div></main>
}
