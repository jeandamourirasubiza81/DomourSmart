import { ArrowLeft, ArrowRight, BookOpen, Eye, EyeOff, KeyRound, Mail } from 'lucide-react'
import { useState } from 'react'
import { Link, useLocation, useNavigate } from 'react-router-dom'
import toast from 'react-hot-toast'
import { useLanguage } from '../context/LanguageContext'
import { signIn, resetPassword, updatePassword } from '../services/authService'
import { requireSupabase, supabaseConfigured } from '../services/supabase'

export default function Login() {
  const { t } = useLanguage()
  const navigate = useNavigate()
  const location = useLocation()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [busy, setBusy] = useState(false)

  const submit = async (event) => {
    event.preventDefault()
    if (!supabaseConfigured) {
      toast.error(t('setupRequired'))
      return
    }
    if (!email.trim() || !password) {
      toast.error('Enter your email and password.')
      return
    }
    setBusy(true)
    try {
      const authResult = await signIn(email.trim(), password)
      const signedInUserId =
        authResult?.user?.id ||
        authResult?.data?.user?.id ||
        (await requireSupabase().auth.getUser()).data?.user?.id

      let role = 'student'
      if (signedInUserId) {
        const { data: profileData, error: profileError } = await requireSupabase()
          .from('profiles')
          .select('role')
          .eq('id', signedInUserId)
          .single()

        if (!profileError && profileData?.role) {
          role = profileData.role
        }
      }

      const fromPath = location.state?.from?.pathname
      if (role === 'admin') {
        const target = fromPath && fromPath.startsWith('/admin') ? fromPath : '/admin'
        navigate(target, { replace: true })
      } else {
        const target =
          fromPath && !fromPath.startsWith('/admin') && fromPath !== '/login'
            ? fromPath
            : '/dashboard'
        navigate(target, { replace: true })
      }
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const forgot = async () => {
    const address = email.trim()
    if (!address) {
      toast.error('Enter your email address first.')
      return
    }
    try {
      await resetPassword(address)
      toast.success(t('passwordResetSent'))
    } catch (error) {
      toast.error(error.message || t('error'))
    }
  }

  return (
    <AuthPage
      eyebrow="WELCOME BACK"
      title={t('signIn')}
      subtitle="Your next lesson is waiting when you are ready."
    >
      {!supabaseConfigured && (
        <div className="notice-banner auth-notice">
          <span className="notice-dot" />
          {t('setupRequired')}
        </div>
      )}
      <form onSubmit={submit}>
        <div className="field">
          <label htmlFor="email">{t('email')}</label>
          <div className="input-icon">
            <Mail size={17} />
            <input
              id="email"
              type="email"
              className="form-control"
              autoComplete="email"
              required
              value={email}
              onChange={(event) => setEmail(event.target.value)}
              placeholder="you@example.com"
            />
          </div>
        </div>
        <div className="field">
          <div className="field-label-row">
            <label htmlFor="password">{t('password')}</label>
            <button type="button" className="text-button" onClick={forgot}>
              {t('forgotPassword')}
            </button>
          </div>
          <div className="input-icon">
            <KeyRound size={17} />
            <input
              id="password"
              className="form-control"
              type={showPassword ? 'text' : 'password'}
              autoComplete="current-password"
              required
              value={password}
              onChange={(event) => setPassword(event.target.value)}
            />
            <button
              className="reveal-password"
              type="button"
              onClick={() => setShowPassword(!showPassword)}
              aria-label="Toggle password visibility"
            >
              {showPassword ? <EyeOff size={17} /> : <Eye size={17} />}
            </button>
          </div>
        </div>
        <button className="btn btn-primary auth-submit" disabled={busy}>
          {busy ? t('loading') : t('navLogin')} <ArrowRight size={16} />
        </button>
      </form>
      <p className="auth-switch">
        {t('noAccount')} <Link to="/register">{t('navSignup')}</Link>
      </p>
    </AuthPage>
  )
}

export function ResetPassword() {
  const { t } = useLanguage()
  const navigate = useNavigate()
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const submit = async (event) => {
    event.preventDefault()
    if (password.length < 8) {
      toast.error(t('passwordMin'))
      return
    }
    setBusy(true)
    try {
      await updatePassword(password)
      toast.success('Password updated.')
      navigate('/dashboard')
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }
  return (
    <AuthPage eyebrow="ACCOUNT SECURITY" title="Set a new password">
      <form onSubmit={submit}>
        <div className="field">
          <label htmlFor="new-password">{t('password')}</label>
          <input
            id="new-password"
            className="form-control"
            type="password"
            minLength="8"
            required
            value={password}
            onChange={(event) => setPassword(event.target.value)}
          />
          <small className="muted">{t('passwordMin')}</small>
        </div>
        <button className="btn btn-primary auth-submit" disabled={busy}>
          {busy ? t('loading') : 'Update password'}
        </button>
      </form>
    </AuthPage>
  )
}

function AuthPage({ eyebrow, title, subtitle, children }) {
  return (
    <main className="auth-page">
      <div className="auth-decoration">
        <span />
        <i />
        <b />
      </div>
      <div className="auth-card card">
        <Link className="auth-back" to="/">
          <ArrowLeft size={15} /> Smart Academy
        </Link>
        <span className="eyebrow">{eyebrow}</span>
        <h1>{title}</h1>
        {subtitle && <p>{subtitle}</p>}
        {children}
      </div>
      <div className="auth-side-note">
        <BookOpen size={18} />
        <span>Learn with purpose. Build your future.</span>
      </div>
    </main>
  )
}
