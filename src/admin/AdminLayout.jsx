import { Menu, ShieldCheck } from 'lucide-react'
import { useState } from 'react'
import { Link, Outlet } from 'react-router-dom'
import Sidebar from '../components/Sidebar'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'

export default function AdminLayout() {
  const [sidebarOpen, setSidebarOpen] = useState(false)
  const { profile } = useAuth()
  const { t } = useLanguage()
  return <main className="page-main admin-area"><div className="container admin-layout">
    <div className={`admin-sidebar-wrap ${sidebarOpen ? 'open' : ''}`}><Sidebar admin close={() => setSidebarOpen(false)} /></div>
    <section className="admin-content"><div className="admin-topline"><button className="icon-btn admin-menu-toggle" onClick={() => setSidebarOpen(!sidebarOpen)} aria-label="Toggle admin menu"><Menu size={19} /></button><div className="admin-identity"><ShieldCheck size={17} /><span>{t('admin')}</span></div><Link to="/profile" className="admin-name">{profile?.full_name || t('admin')}</Link></div><Outlet /></section>
  </div></main>
}
