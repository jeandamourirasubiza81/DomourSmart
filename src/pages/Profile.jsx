import { Camera, Check, Mail, ShieldCheck, UserRound } from 'lucide-react'
import { useEffect, useState } from 'react'
import toast from 'react-hot-toast'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'
import { requireSupabase } from '../services/supabase'

export default function Profile() {
  const { user, profile } = useAuth()
  const { t } = useLanguage()
  const [name, setName] = useState(profile?.full_name || '')
  const [busy, setBusy] = useState(false)
  useEffect(() => setName(profile?.full_name || ''), [profile])
  const save = async (event) => {
    event.preventDefault()
    if (name.trim().length < 2) { toast.error('Enter your full name.'); return }
    setBusy(true)
    try {
      const { error } = await requireSupabase().from('profiles').update({ full_name: name.trim() }).eq('id', user.id)
      if (error) throw error
      toast.success('Profile updated. Reload the page to see your changes.')
    } catch (error) { toast.error(error.message || t('error')) } finally { setBusy(false) }
  }
  return <main className="page-main"><div className="container profile-page"><span className="eyebrow">{t('settings')}</span><h1 className="page-title">{t('profile')}</h1><p className="page-subtitle">Manage your account information.</p><div className="profile-layout"><div className="profile-avatar-card card"><div className="profile-avatar-large">{(name || user?.email || 'S').charAt(0).toUpperCase()}<span><Camera size={15} /></span></div><h2>{name || 'Student'}</h2><p>{user?.email}</p><span className="profile-role"><ShieldCheck size={14} /> {profile?.role === 'admin' ? t('admin') : t('student')}</span></div><form className="profile-form card" onSubmit={save}><h2>Personal information</h2><p>Update the name associated with your learning account.</p><div className="field"><label htmlFor="full-name">{t('fullName')}</label><div className="input-icon"><UserRound size={17} /><input id="full-name" className="form-control" value={name} onChange={(event) => setName(event.target.value)} required minLength="2" /></div></div><div className="field"><label>{t('email')}</label><div className="input-icon"><Mail size={17} /><input className="form-control" value={user?.email || ''} disabled /><small>Managed securely by Supabase Authentication.</small></div></div><button className="btn btn-primary" disabled={busy}>{busy ? t('loading') : <><Check size={16} /> Save changes</>}</button></form></div></div></main>
}
