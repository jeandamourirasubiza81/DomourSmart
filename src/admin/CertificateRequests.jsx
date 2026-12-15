import { useEffect, useState } from 'react'
import { Award, Check, X } from 'lucide-react'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

export default function CertificateRequests() {
  const { t } = useLanguage()
  const [rows, setRows] = useState([])
  const [busy, setBusy] = useState('')
  const load = async () => {
    const { data, error } = await requireSupabase().from('certificate_requests')
      .select('id,status,level,created_at,profiles(full_name),courses(title),certificates(certificate_number)').order('created_at', { ascending: false })
    if (error) throw error
    setRows(data)
  }
  useEffect(() => { load().catch((error) => toast.error(error.message || t('error'))) }, [])
  const review = async (id, decision) => {
    setBusy(id)
    try {
      const { error } = await requireSupabase().rpc(decision === 'approved' ? 'approve_certificate_request' : 'reject_certificate_request', { p_request_id: id })
      if (error) throw error
      await load()
      toast.success(decision === 'approved' ? 'Certificate approved and issued.' : 'Request rejected.')
    } catch (error) { toast.error(error.message || t('error')) } finally { setBusy('') }
  }
  return <div className="admin-page"><div className="admin-page-heading"><div><span className="eyebrow"><Award size={14} /> {t('admin')}</span><h1 className="page-title">{t('certificateRequests')}</h1><p className="page-subtitle">Review eligibility and approve official certificates.</p></div><span className="tag">{rows.filter((row) => row.status === 'pending').length} awaiting review</span></div>
    <div className="admin-table-wrap card"><table className="admin-table"><thead><tr><th>Student</th><th>Course and level</th><th>Requested</th><th>Status</th><th /></tr></thead><tbody>{rows.map((row) => <tr key={row.id}><td><strong>{row.profiles?.full_name || 'Student'}</strong></td><td>{row.courses?.title}<small>{row.level}</small></td><td>{new Date(row.created_at).toLocaleDateString()}</td><td><span className={`table-status ${row.status === 'approved' ? 'published' : row.status === 'rejected' ? 'draft' : 'pending'}`}>{t(row.status === 'pending' ? 'pendingReview' : row.status)}</span>{row.certificates?.certificate_number && <small>{row.certificates.certificate_number}</small>}</td><td className="table-actions">{row.status === 'pending' && <><button className="btn btn-primary btn-small" disabled={busy === row.id} onClick={() => review(row.id, 'approved')}><Check size={14} /> {t('approve')}</button><button className="btn btn-outline btn-small" disabled={busy === row.id} onClick={() => review(row.id, 'rejected')}><X size={14} /> {t('reject')}</button></>}</td></tr>)}</tbody></table>{!rows.length && <div className="empty-state">{t('noResults')}</div>}</div>
  </div>
}
