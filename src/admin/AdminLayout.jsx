
import { Menu, ShieldCheck, UserRound } from 'lucide-react'
import { useState } from 'react'
import { Link, Outlet } from 'react-router-dom'

import AdminSidebar from './AdminSidebar'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'

export default function AdminLayout() {
  const [sidebarOpen, setSidebarOpen] = useState(false)

  const { profile, user } = useAuth()
  const { t } = useLanguage()

  const adminName =
    profile?.full_name || user?.email || t('admin')

  return (
    <div className="admin-console">

      {/* Mobile overlay */}
      <div
        className={`admin-sidebar-overlay ${sidebarOpen ? 'visible' : ''}`}
        onClick={() => setSidebarOpen(false)}
      />

      {/* Admin Sidebar */}
      <div
        className={`admin-sidebar-container ${
          sidebarOpen ? 'open' : ''
        }`}
      >
        <AdminSidebar
          close={() => setSidebarOpen(false)}
          onClose={() => setSidebarOpen(false)}
        />
      </div>

      {/* Main Admin Area */}
      <div className="admin-main">

        {/* Header */}
        <header className="admin-header">

          <div className="admin-header-left">
            <button
              className="admin-mobile-menu"
              onClick={() => setSidebarOpen(true)}
              aria-label="Open admin menu"
            >
              <Menu size={21} />
            </button>

            <div className="admin-header-title">
              <ShieldCheck size={19} />
              <span>Administration</span>
              <span className="admin-header-divider">/</span>
              <small>SmartAcademy</small>
            </div>
          </div>

          <div className="admin-header-actions">

            <Link to="/profile" className="admin-profile-link">
              <span className="admin-profile-avatar">
                {adminName.charAt(0).toUpperCase()}
              </span>

              <span className="admin-profile-info">
                <strong>{profile?.full_name || t('admin')}</strong>
                <small>Administrator</small>
              </span>

              <UserRound size={16} />
            </Link>

          </div>
        </header>

        {/* Admin Pages */}
        <main className="admin-content">
          <Outlet />
        </main>

        {/* Footer */}
        <footer className="admin-footer">
          <span>SmartAcademy Administration</span>
          <span>Secure Management Panel</span>
        </footer>

      </div>
    </div>
  )
}
