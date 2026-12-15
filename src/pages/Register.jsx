import { ArrowRight, Eye, EyeOff, UserRound } from 'lucide-react'
import { useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import toast from 'react-hot-toast'
import { useLanguage } from '../context/LanguageContext'
import { signUp } from '../services/authService'
import { supabaseConfigured } from '../services/supabase'

export default function Register() {
  const { t } = useLanguage()
  const navigate = useNavigate()
  const [form, setForm] = useState({ fullName: '', email: '', password: '' })
  const [showPassword, setShowPassword] = useState(false)
  const [busy, setBusy] = useState(false)
  const change = (event) => setForm((previous) => ({ ...previous, [event.target.name]: event.target.value }))
  const submit = async (event) => {
    event.preventDefault()
    if (!supabaseConfigured) { toast.error(t('setupRequired')); return }
    if (form.fullName.trim().length < 2 || form.password.length < 8) { toast.error('Enter your name and a password with at least 8 characters.'); return }
    setBusy(true)
    try {
      const { session } = await signUp(form.fullName.trim(), form.email.trim(), form.password)
      if (session) navigate('/dashboard')
      else { toast.success(t('signUpSuccess')); navigate('/login') }
    } catch (error) { toast.error(error.message || t('error')) } finally { setBusy(false) }
  }
  return <main className="auth-page"><div className="auth-decoration"><span /><i /><b /></div><div className="auth-card card"><Link className="auth-back" to="/">← Smart Academy</Link><span className="eyebrow">YOUR NEXT CHAPTER</span><h1>{t('createAccount')}</h1><p>Create your student account and start building practical skills.</p>{!supabaseConfigured && <div className="notice-banner auth-notice"><span className="notice-dot" />{t('setupRequired')}</div>}
    <form onSubmit={submit}><div className="field"><label htmlFor="fullName">{t('fullName')}</label><div className="input-icon"><UserRound size={17} /><input id="fullName" name="fullName" className="form-control" autoComplete="name" required minLength="2" value={form.fullName} onChange={change} /></div></div><div className="field"><label htmlFor="email">{t('email')}</label><input id="email" name="email" type="email" className="form-control" autoComplete="email" required value={form.email} onChange={change} placeholder="you@example.com" /></div><div className="field"><label htmlFor="password">{t('password')}</label><div className="input-icon"><input id="password" name="password" className="form-control" type={showPassword ? 'text' : 'password'} autoComplete="new-password" minLength="8" required value={form.password} onChange={change} /><button className="reveal-password" type="button" onClick={() => setShowPassword(!showPassword)} aria-label="Toggle password visibility">{showPassword ? <EyeOff size={17} /> : <Eye size={17} />}</button></div><small className="muted">{t('passwordMin')}</small></div><button className="btn btn-primary auth-submit" disabled={busy}>{busy ? t('loading') : t('navSignup')} <ArrowRight size={16} /></button></form>
    <p className="auth-switch">{t('haveAccount')} <Link to="/login">{t('navLogin')}</Link></p><small className="auth-security">Accounts are securely managed with Supabase Authentication.</small>
  </div><div className="auth-side-note">Learn with purpose. Build your future.</div></main>
}
