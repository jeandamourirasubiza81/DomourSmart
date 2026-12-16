import { Activity } from 'lucide-react'
import { useEffect, useState } from 'react'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

export default function UserActivity() {
  const { t } = useLanguage()
  const [events, setEvents] = useState([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    let active = true
    requireSupabase().from('admin_activity_events')
      .select('id,user_id,email,event_type,event_status,created_at')
      .order('created_at', { ascending: false })
      .limit(100)
      .then(({ data, error }) => {
        if (error) throw error
        if (active) setEvents(data || [])
      })
      .catch((error) => { if (active) toast.error(error.message || t('error')) })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [t])

  return <div className="admin-page">
    <div className="admin-page-heading"><div><span className="eyebrow"><Activity size={14} /> {t('admin')}</span><h1 className="page-title">{t('userActivity')}</h1><p className="page-subtitle">{t('recordedActivitySummary')}</p></div><span className="tag">{events.length} {t('events')}</span></div>
    <div className="notice-banner">{t('activityCoverageNotice')}</div>
    <div className="admin-table-wrap card"><table className="admin-table"><thead><tr><th>{t('event')}</th><th>{t('user')}</th><th>{t('userId')}</th><th>{t('status')}</th><th>{t('timestamp')}</th></tr></thead><tbody>
      {events.map((event) => <tr key={event.id}><td><strong>{t(event.event_type)}</strong></td><td>{event.email || t('unknownUser')}</td><td><code>{event.user_id || '—'}</code></td><td><span className="table-status published">{t(event.event_status)}</span></td><td><time dateTime={event.created_at}>{new Date(event.created_at).toLocaleString()}</time></td></tr>)}
    </tbody></table>
      {loading && <div className="empty-state">{t('loading')}</div>}
      {!loading && !events.length && <div className="empty-state">{t('noResults')}</div>}
    </div>
  </div>
}
