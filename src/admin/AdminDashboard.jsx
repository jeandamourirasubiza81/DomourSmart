import { Award, BookOpen, ClipboardCheck, Users } from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import toast from 'react-hot-toast'
import { Area, AreaChart, Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

export default function AdminDashboard() {
  const { t } = useLanguage()
  const [stats, setStats] = useState(null)
  const [recentUsers, setRecentUsers] = useState([])
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    let active = true
    const client = requireSupabase()
    Promise.all([
      client.rpc('admin_get_dashboard_stats'),
      client.rpc('admin_list_users', {
        p_search: null,
        p_role: null,
        p_status: null,
        p_limit: 6,
        p_offset: 0,
      }),
    ]).then(([statsResult, usersResult]) => {
      if (statsResult.error) throw statsResult.error
      if (usersResult.error) throw usersResult.error
      if (active) {
        setStats(statsResult.data)
        setRecentUsers(usersResult.data || [])
      }
    }).catch((loadError) => {
      if (active) {
        setError(loadError.message || t('error'))
        toast.error(loadError.message || t('error'))
      }
    }).finally(() => {
      if (active) setLoading(false)
    })
    return () => { active = false }
  }, [t])

  const cards = [
    { label: t('totalUsers'), value: stats?.total_users, icon: Users, tone: 'violet' },
    { label: t('students'), value: stats?.total_students, icon: Users, tone: 'blue' },
    { label: t('administrators'), value: stats?.total_administrators, icon: Users, tone: 'green' },
    { label: t('totalCourses'), value: stats?.total_courses, icon: BookOpen, tone: 'orange' },
    { label: t('publishedCourses'), value: stats?.published_courses, icon: BookOpen, tone: 'green' },
    { label: t('totalEnrollments'), value: stats?.total_enrollments, icon: ClipboardCheck, tone: 'blue' },
    { label: t('pendingCertificates'), value: stats?.pending_certificate_requests, icon: Award, tone: 'orange' },
  ]

  const quickLinks = [
    { label: t('manageUsers'), href: '/admin/users', icon: Users },
    { label: t('manageCourses'), href: '/admin/courses', icon: BookOpen },
    { label: t('examResults'), href: '/admin/results', icon: ClipboardCheck },
    { label: t('certificateRequests'), href: '/admin/certificate-requests', icon: Award },
  ]

  return <div className="admin-page">
    <div className="admin-page-heading">
      <div><span className="eyebrow">{t('adminOverview')}</span><h1 className="page-title">{t('welcome')}</h1><p className="page-subtitle">{t('dashboardSummary')}</p></div>
      <span className="admin-live"><i /> {t('liveDatabase')}</span>
    </div>
    {error && <div className="notice-banner admin-error" role="alert">{error}</div>}
    <div className="admin-stats">{cards.map(({ label, value, icon: Icon, tone }) => <div className="admin-stat card" key={label}>
      <span className={`stat-icon ${tone}`}><Icon size={19} /></span><small>{label}</small><strong>{value == null ? '—' : Number(value).toLocaleString()}</strong>
    </div>)}</div>
    <div className="admin-dash-grid">
      <section className="admin-chart card">
        <div className="dashboard-section-heading"><div><h2>{t('registrationTrend')}</h2><p>{t('lastSixMonths')}</p></div></div>
        {!stats ? <div className="empty-state">{loading ? t('loading') : t('noResults')}</div> : <ResponsiveContainer width="100%" height={240}>
          <AreaChart data={stats?.registration_trend || []} margin={{ left: -18, right: 8, top: 14, bottom: 0 }}>
            <defs><linearGradient id="adminRegistrationGradient" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#6558d3" stopOpacity=".22" /><stop offset="100%" stopColor="#6558d3" stopOpacity="0" /></linearGradient></defs>
            <CartesianGrid vertical={false} stroke="#eef0f4" />
            <XAxis dataKey="month" axisLine={false} tickLine={false} tick={{ fill: '#8b94a7', fontSize: 11 }} />
            <YAxis allowDecimals={false} axisLine={false} tickLine={false} tick={{ fill: '#8b94a7', fontSize: 11 }} />
            <Tooltip />
            <Area dataKey="registrations" type="monotone" stroke="#6558d3" strokeWidth={2.5} fill="url(#adminRegistrationGradient)" />
          </AreaChart>
        </ResponsiveContainer>}
      </section>
      <section className="admin-chart card">
        <div className="dashboard-section-heading"><div><h2>{t('enrollmentTrend')}</h2><p>{t('lastSixMonths')}</p></div></div>
        {!stats ? <div className="empty-state">{loading ? t('loading') : t('noResults')}</div> : <ResponsiveContainer width="100%" height={240}>
          <AreaChart data={stats?.enrollment_trend || []} margin={{ left: -18, right: 8, top: 14, bottom: 0 }}>
            <defs><linearGradient id="adminEnrollmentGradient" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#32916c" stopOpacity=".2" /><stop offset="100%" stopColor="#32916c" stopOpacity="0" /></linearGradient></defs>
            <CartesianGrid vertical={false} stroke="#eef0f4" />
            <XAxis dataKey="month" axisLine={false} tickLine={false} tick={{ fill: '#8b94a7', fontSize: 11 }} />
            <YAxis allowDecimals={false} axisLine={false} tickLine={false} tick={{ fill: '#8b94a7', fontSize: 11 }} />
            <Tooltip />
            <Area dataKey="enrollments" type="monotone" stroke="#32916c" strokeWidth={2.5} fill="url(#adminEnrollmentGradient)" />
          </AreaChart>
        </ResponsiveContainer>}
      </section>
      <section className="admin-chart card">
        <div className="dashboard-section-heading"><div><h2>{t('courseStatistics')}</h2><p>{t('publishedAndDraftCourses')}</p></div></div>
        {!stats ? <div className="empty-state">{loading ? t('loading') : t('noResults')}</div> : <ResponsiveContainer width="100%" height={210}>
          <BarChart data={stats?.course_summary || []} margin={{ left: -18, right: 8, top: 14, bottom: 0 }}>
            <CartesianGrid vertical={false} stroke="#eef0f4" />
            <XAxis dataKey="name" axisLine={false} tickLine={false} tick={{ fill: '#8b94a7', fontSize: 11 }} />
            <YAxis allowDecimals={false} axisLine={false} tickLine={false} tick={{ fill: '#8b94a7', fontSize: 11 }} />
            <Tooltip />
            <Bar dataKey="value" fill="#6558d3" radius={[5, 5, 0, 0]} />
          </BarChart>
        </ResponsiveContainer>}
      </section>
      <section className="admin-quick-links card">
        <h2>{t('quickAccess')}</h2><p>{t('managePlatform')}</p>
        {quickLinks.map(({ label, icon: Icon, href }) => <Link key={href} to={href}><span><Icon size={17} />{label}</span><b>→</b></Link>)}
      </section>
      <section className="admin-chart card admin-recent-users">
        <div className="dashboard-section-heading"><div><h2>{t('recentRegistrations')}</h2><p>{t('latestRegisteredAccounts')}</p></div><Link to="/admin/users" className="text-button">{t('viewAll')}</Link></div>
        <div className="admin-recent-list">{recentUsers.map((user) => <div className="admin-recent-user" key={user.id}>
          <span className="student-table-name"><i>{user.full_name?.charAt(0) || 'S'}</i><span><strong>{user.full_name || t('student')}</strong><small>{user.email}</small></span></span>
          <time dateTime={user.created_at}>{new Date(user.created_at).toLocaleDateString()}</time>
        </div>)}
        {!recentUsers.length && <div className="empty-state">{loading ? t('loading') : t('noResults')}</div>}</div>
      </section>
    </div>
  </div>
}
