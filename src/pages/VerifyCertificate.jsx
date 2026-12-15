import { BadgeCheck, Search, ShieldCheck, XCircle } from 'lucide-react'
import { useEffect, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import toast from 'react-hot-toast'
import { useLanguage } from '../context/LanguageContext'
import { getCertificateByNumber } from '../services/certificateService'
import { supabaseConfigured } from '../services/supabase'

export default function VerifyCertificate() {
  const { t } = useLanguage()
  const [params, setParams] = useSearchParams()
  const [number, setNumber] = useState(params.get('id') || '')
  const [certificate, setCertificate] = useState(null)
  const [checked, setChecked] = useState(false)
  const [busy, setBusy] = useState(false)
  const verify = async (event) => {
    event?.preventDefault()
    if (!number.trim()) { toast.error('Enter a certificate ID.'); return }
    if (!supabaseConfigured) { toast.error(t('setupRequired')); return }
    setBusy(true)
    try { const row = await getCertificateByNumber(number.trim()); setCertificate(row); setChecked(true); setParams({ id: number.trim() }, { replace: true }) }
    catch (error) { toast.error(error.message || t('error')) } finally { setBusy(false) }
  }
  useEffect(() => { if (params.get('id') && supabaseConfigured) verify() }, [])
  return <main className="page-main verify-page"><div className="container verify-container"><div className="verify-heading"><span className="verify-shield"><ShieldCheck size={26} /></span><span className="eyebrow">{t('publicVerification')}</span><h1 className="page-title">{t('verifyCertificate')}</h1><p className="page-subtitle">Confirm the authenticity of a Smart Academy certificate.</p></div><form className="verify-form card" onSubmit={verify}><label htmlFor="cert-number">{t('certificateId')}</label><div className="verify-input-row"><input id="cert-number" className="form-control" value={number} onChange={(event) => setNumber(event.target.value)} placeholder="SA-XXXXXXXXXXXX" /><button className="btn btn-primary" disabled={busy}><Search size={16} /> {busy ? t('loading') : t('verify')}</button></div></form>
    {checked && (certificate ? <div className="verification-result verified card"><span><BadgeCheck size={22} /></span><div><strong>{t('verifiedCertificate')}</strong><p>{certificate.student_name} completed <b>{certificate.level} · {certificate.course_title}</b>.</p><small>Certificate ID {certificate.certificate_number} · Completed {new Date(certificate.completed_at).toLocaleDateString()} · Issued {new Date(certificate.issued_at).toLocaleDateString()}</small></div></div> : <div className="verification-result invalid card"><span><XCircle size={22} /></span><div><strong>{t('invalidCertificate')}</strong><p>Check the ID and try again.</p></div></div>)}
  </div></main>
}
