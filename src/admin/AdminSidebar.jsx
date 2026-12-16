import {
  Activity,
  Award,
  BookOpen,
  ClipboardCheck,
  FileQuestion,
  GraduationCap,
  LayoutDashboard,
  Settings,
  ShieldCheck,
  Users,
  X,
} from 'lucide-react'

import { NavLink } from 'react-router-dom'
import { useLanguage } from '../context/LanguageContext'

export default function AdminSidebar({ close, onClose }) {
  const { t } = useLanguage()

  const sections = [
    {
      title: 'OVERVIEW',
      links: [
        { to: '/admin', label: t('adminOverview'), icon: LayoutDashboard, end: true },
        { to: '/admin/activity', label: t('userActivity'), icon: Activity },
      ],
    },
    {
      title: 'ACADEMY MANAGEMENT',
      links: [
        { to: '/admin/users', label: t('manageUsers'), icon: Users },
        { to: '/admin/students', label: t('manageStudents'), icon: GraduationCap },
        { to: '/admin/courses', label: t('manageCourses'), icon: BookOpen },
        { to: '/admin/lessons', label: t('manageLessons'), icon: FileQuestion },
      ],
    },
    {
      title: 'ASSESSMENTS',
      links: [
        { to: '/admin/quizzes', label: t('manageQuizzes'), icon: ClipboardCheck },
        { to: '/admin/results', label: t('examResults'), icon: Activity },
      ],
    },
    {
      title: 'CERTIFICATES & SETTINGS',
      links: [
        { to: '/admin/certificate-requests', label: t('certificateRequests'), icon: Award },
        { to: '/admin/certificates', label: t('issuedCertificates'), icon: ShieldCheck },
        { to: '/admin/settings', label: t('settings'), icon: Settings },
      ],
    },
    {
      title: 'STUDENT VIEW',
      links: [
        { to: '/dashboard', label: 'Student Dashboard', icon: BookOpen },
      ],
    },
  ]

  return (
    <aside className="admin-sidebar">
      <div className="admin-sidebar-brand">
        <span className="admin-brand-icon">
          <GraduationCap size={22} />
        </span>

        <span>
          <strong>SmartAcademy</strong>
          <small>ADMINISTRATION</small>
        </span>

        <button
          className="admin-close-sidebar"
          onClick={onClose}
          aria-label="Close sidebar"
        >
          <X size={19} />
        </button>
      </div>

      <div className="admin-sidebar-content">
        {sections.map((section) => (
          <div className="admin-nav-section" key={section.title}>
            <p className="admin-nav-heading">{section.title}</p>

            {section.links.map(({ to, label, icon: Icon, end }) => (
              <NavLink
                key={to}
                to={to}
                end={end}
                onClick={close}
                className={({ isActive }) =>
                  `admin-nav-link ${isActive ? 'active' : ''}`
                }
              >
                <Icon size={18} />
                <span>{label}</span>
              </NavLink>
            ))}
          </div>
        ))}
      </div>

      <div className="admin-sidebar-footer">
        <ShieldCheck size={17} />
        <span>
          <strong>Administrator</strong>
          <small>Secure management panel</small>
        </span>
      </div>
    </aside>
  )
}
