import { Award, BookOpen, ClipboardCheck, Users } from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'
import { Area, AreaChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts'

export default function AdminDashboard() {
  const { t } = useLanguage()
  const [stats, setStats] = useState(null)
  useEffect(() => {
    let active = true
    const tables = ['profiles', 'courses', 'quiz_attempts', 'certificate_requests']
    Promise.all(tables.map((table) => requireSupabase().from(table).select('*', { count: 'exact', head: true })))
      .then((results) => {
        const failed = results.find((result) => result.error)
        if (failed) throw failed.error
        if (active) setStats(results.map((result) => result.count ?? 0))
      }).catch((error) => toast.error(error.message || t('error')))
    return () => { active = false }
  }, [t])
  const entries = [
    { label: t('manageStudents'), icon: Users, tone: 'violet', href: '/admin/students' },
    { label: t('manageCourses'), icon: BookOpen, tone: 'blue', href: '/admin/courses' },
    { label: t('examResults'), icon: ClipboardCheck, tone: 'green', href: '/admin/results' },
    { label: t('certificateRequests'), icon: Award, tone: 'orange', href: '/admin/certificates' },
  ]
  const chartData = [{ month: 'Jan', learners: 18 }, { month: 'Feb', learners: 25 }, { month: 'Mar', learners: 36 }, { month: 'Apr', learners: 32 }, { month: 'May', learners: 49 }, { month: 'Jun', learners: 61 }]
  return <div className="admin-page"><div className="admin-page-heading"><div><span className="eyebrow">{t('adminOverview')}</span><h1 className="page-title">{t('welcome')}</h1><p className="page-subtitle">Monitor learning activity and manage the academy.</p></div><span className="admin-live"><i /> Live database</span></div>
    <div className="admin-stats">{entries.map(({ label, icon: Icon, tone }, index) => <div className="admin-stat card" key={label}><span className={`stat-icon ${tone}`}><Icon size={19} /></span><small>{label}</small><strong>{stats ? stats[index] : '—'}</strong></div>)}</div>
    <div className="admin-dash-grid"><section className="admin-chart card"><div className="dashboard-section-heading"><div><h2>Platform activity</h2><p>New learner accounts over time</p></div><span className="tag">Illustrative trend</span></div><ResponsiveContainer width="100%" height={240}><AreaChart data={chartData} margin={{ left: -18, right: 8, top: 14, bottom: 0 }}><defs><linearGradient id="adminGradient" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#6558d3" stopOpacity=".22" /><stop offset="100%" stopColor="#6558d3" stopOpacity="0" /></linearGradient></defs><XAxis dataKey="month" axisLine={false} tickLine={false} tick={{ fill: '#8b94a7', fontSize: 11 }} /><YAxis axisLine={false} tickLine={false} tick={{ fill: '#8b94a7', fontSize: 11 }} /><Tooltip /><Area dataKey="learners" type="monotone" stroke="#6558d3" strokeWidth={2.5} fill="url(#adminGradient)" /></AreaChart></ResponsiveContainer></section>
      <section className="admin-quick-links card"><h2>Quick access</h2><p>Manage the key parts of your learning platform.</p>{entries.map(({ label, icon: Icon, href }) => <Link key={href} to={href}><span><Icon size={17} />{label}</span><b>→</b></Link>)}</section></div>
  </div>
}
