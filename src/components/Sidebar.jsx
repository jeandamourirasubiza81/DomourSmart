import { Activity, Award, BookOpen, ClipboardList, LayoutDashboard, Settings, Shield, Users } from 'lucide-react'
import { NavLink } from 'react-router-dom'
import { useLanguage } from '../context/LanguageContext'

export default function Sidebar({ admin = false, close }) {
  const { t } = useLanguage()
  const links = admin ? [
    ['/admin', LayoutDashboard, t('adminOverview')], ['/admin/users', Users, t('manageUsers')],
    ['/admin/activity', Activity, t('userActivity')], ['/admin/students', Users, t('manageStudents')],
    ['/admin/courses', BookOpen, t('manageCourses')], ['/admin/lessons', ClipboardList, t('manageLessons')],
    ['/admin/quizzes', ClipboardList, t('manageQuizzes')], ['/admin/results', ClipboardList, t('examResults')],
    ['/admin/certificate-requests', Award, t('certificateRequests')],
    ['/admin/certificates', Shield, t('issuedCertificates')], ['/admin/settings', Settings, t('settings')],
  ] : [
    ['/dashboard', LayoutDashboard, t('dashboard')], ['/courses', BookOpen, t('navCourses')],
    ['/certificates', Award, t('myCertificates')], ['/verify-certificate', Shield, t('verifyCertificate')],
    ['/profile', Settings, t('profile')],
  ]
  return <aside className="sidebar"><div className="sidebar-label">{admin ? t('admin') : t('account')}</div>{links.map(([to, Icon, label]) => <NavLink key={to} to={to} end={to === '/admin'} onClick={close} className={({ isActive }) => `side-link ${isActive ? 'active' : ''}`}><Icon size={18} /><span>{label}</span></NavLink>)}</aside>
}
