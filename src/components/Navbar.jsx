import { BookOpen, ChevronDown, Globe2, Menu, X } from 'lucide-react'
import { useState } from 'react'
import { Link, NavLink, useNavigate } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'
import { signOut } from '../services/authService'
import toast from 'react-hot-toast'

export default function Navbar() {
  const { t, language, setLanguage } = useLanguage()
  const { user, profile } = useAuth()
  const [open, setOpen] = useState(false)
  const navigate = useNavigate()
  const logout = async () => {
    try { await signOut(); toast.success(t('signOut')); navigate('/') } catch (error) { toast.error(error.message) }
  }
  return <header className="site-header">
    <div className="container navbar">
      <Link className="brand" to="/"><span className="brand-mark"><BookOpen size={19} /></span><span>smart<span>academy</span></span></Link>
      <button className="mobile-toggle icon-btn" onClick={() => setOpen(!open)} aria-label="Toggle navigation">{open ? <X size={20} /> : <Menu size={20} />}</button>
      <nav className={`nav-links ${open ? 'nav-open' : ''}`}>
        <NavLink to="/" onClick={() => setOpen(false)}>{t('navHome')}</NavLink>
        <NavLink to="/courses" onClick={() => setOpen(false)}>{t('navCourses')}</NavLink>
        {user && <NavLink to="/dashboard" onClick={() => setOpen(false)}>{t('navDashboard')}</NavLink>}
      </nav>
      <div className="nav-actions">
        <label className="language-select"><Globe2 size={16} /><select aria-label="Language" value={language} onChange={(event) => setLanguage(event.target.value)}><option value="en">EN</option><option value="rw">RW</option></select><ChevronDown size={13} /></label>
        {user ? <div className="nav-user"><Link className="avatar" to="/profile">{(profile?.full_name || user.email || 'S').charAt(0).toUpperCase()}</Link><button className="btn btn-outline btn-small nav-logout" onClick={logout}>{t('signOut')}</button></div> : <><Link className="nav-login" to="/login">{t('navLogin')}</Link><Link className="btn btn-primary btn-small" to="/register">{t('navSignup')}</Link></>}
      </div>
    </div>
  </header>
}
