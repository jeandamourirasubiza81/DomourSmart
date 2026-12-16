import { useEffect, useState } from 'react'
import { Search, UserRound, X } from 'lucide-react'
import toast from 'react-hot-toast'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'
import { requireSupabase } from '../services/supabase'

const PAGE_SIZE = 20

function formatDate(value) {
  return value ? new Date(value).toLocaleString() : '—'
}

export default function ManageUsers() {
  const { session, user: currentUser } = useAuth()
  const { t } = useLanguage()
  const [rows, setRows] = useState([])
  const [search, setSearch] = useState('')
  const [role, setRole] = useState('')
  const [status, setStatus] = useState('')
  const [page, setPage] = useState(0)
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(true)
  const [loadError, setLoadError] = useState('')
  const [refresh, setRefresh] = useState(0)
  const [busyUser, setBusyUser] = useState('')
  const [selectedUser, setSelectedUser] = useState(null)
  const [details, setDetails] = useState(null)
  const [detailsLoading, setDetailsLoading] = useState(false)
  const [detailsError, setDetailsError] = useState('')

  useEffect(() => {
    let active = true
    const timer = window.setTimeout(async () => {
      setLoading(true)
      setLoadError('')
      try {
        const { data, error } = await requireSupabase().rpc('admin_list_users', {
          p_search: search.trim() || null,
          p_role: role || null,
          p_status: status || null,
          p_limit: PAGE_SIZE,
          p_offset: page * PAGE_SIZE,
        })
        if (error) throw error
        if (!active) return
        setRows(data || [])
        setTotal(Number(data?.[0]?.total_count || 0))
      } catch (error) {
        if (active) {
          setLoadError(error.message || t('error'))
          toast.error(error.message || t('error'))
        }
      } finally {
        if (active) setLoading(false)
      }
    }, search ? 250 : 0)
    return () => { active = false; window.clearTimeout(timer) }
  }, [search, role, status, page, refresh, t])

  useEffect(() => {
    let active = true
    if (!selectedUser) {
      setDetails(null)
      setDetailsError('')
      return () => { active = false }
    }

    setDetailsLoading(true)
    setDetailsError('')
    const client = requireSupabase()
    Promise.all([
      client.from('enrollments').select('id,enrolled_at,courses(title)').eq('student_id', selectedUser.id).order('enrolled_at', { ascending: false }),
      client.from('lesson_progress').select('id,completed_at,lessons(title,courses(title))').eq('student_id', selectedUser.id).not('completed_at', 'is', null).order('completed_at', { ascending: false }).limit(100),
      client.from('lesson_progress').select('id', { count: 'exact', head: true }).eq('student_id', selectedUser.id).not('completed_at', 'is', null),
      client.from('quiz_attempts').select('id,score,passed,submitted_at,quizzes(title,courses(title))').eq('student_id', selectedUser.id).order('submitted_at', { ascending: false }).limit(100),
      client.from('quiz_attempts').select('id', { count: 'exact', head: true }).eq('student_id', selectedUser.id),
    ]).then(([enrollments, progress, progressCount, attempts, attemptCount]) => {
      const failed = [enrollments, progress, progressCount, attempts, attemptCount].find((result) => result.error)
      if (failed?.error) throw failed.error
      if (active) setDetails({
        enrollments: enrollments.data || [],
        progress: progress.data || [],
        progressCount: progressCount.count || 0,
        attempts: attempts.data || [],
        attemptCount: attemptCount.count || 0,
      })
    }).catch((error) => {
      if (active) setDetailsError(error.message || t('error'))
    }).finally(() => {
      if (active) setDetailsLoading(false)
    })
    return () => { active = false }
  }, [selectedUser, t])

  const updateRole = async (row, nextRole) => {
    if (nextRole === row.role) return
    const confirmation = window.confirm(t('confirmRoleChange'))
    if (!confirmation) return
    setBusyUser(row.id)
    try {
      const { error } = await requireSupabase().rpc('admin_set_user_role', { p_user_id: row.id, p_role: nextRole })
      if (error) throw error
      toast.success(t('roleUpdated'))
      setRefresh((value) => value + 1)
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusyUser('')
    }
  }

  const updateStatus = async (row) => {
    const action = row.account_status === 'suspended' ? 'reactivate' : 'suspend'
    if (!window.confirm(action === 'suspend' ? t('confirmSuspend') : t('confirmReactivate'))) return
    setBusyUser(row.id)
    try {
      const response = await fetch('/api/admin-users', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${session?.access_token || ''}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ user_id: row.id, action }),
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || t('error'))
      toast.success(action === 'suspend' ? t('accountSuspended') : t('accountReactivated'))
      setRefresh((value) => value + 1)
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusyUser('')
    }
  }

  const pageCount = Math.max(1, Math.ceil(total / PAGE_SIZE))

  return <div className="admin-page">
    <div className="admin-page-heading"><div><span className="eyebrow">{t('admin')}</span><h1 className="page-title">{t('manageUsers')}</h1><p className="page-subtitle">{t('userManagementSummary')}</p></div><span className="tag">{total.toLocaleString()} {t('users')}</span></div>
    <div className="admin-user-filters">
      <label className="search-field admin-search"><Search size={17} /><input value={search} onChange={(event) => { setSearch(event.target.value); setPage(0) }} placeholder={t('searchUsers')} /></label>
      <label><span>{t('role')}</span><select className="form-control" value={role} onChange={(event) => { setRole(event.target.value); setPage(0) }}><option value="">{t('allRoles')}</option><option value="student">{t('student')}</option><option value="admin">{t('admin')}</option></select></label>
      <label><span>{t('accountStatus')}</span><select className="form-control" value={status} onChange={(event) => { setStatus(event.target.value); setPage(0) }}><option value="">{t('allStatuses')}</option><option value="active">{t('active')}</option><option value="suspended">{t('suspended')}</option></select></label>
    </div>
    {loadError && <div className="notice-banner admin-error" role="alert">{loadError}</div>}
    <div className="admin-table-wrap card">
      <table className="admin-table"><thead><tr><th>{t('user')}</th><th>{t('role')}</th><th>{t('accountStatus')}</th><th>{t('registered')}</th><th>{t('lastLogin')}</th><th>{t('actions')}</th></tr></thead>
        <tbody>{rows.map((row) => <tr key={row.id}>
          <td><span className="student-table-name"><i>{row.full_name?.charAt(0) || 'S'}</i><span><strong>{row.full_name || t('student')}</strong><small>{row.email}</small></span></span></td>
          <td><select className="admin-inline-select" aria-label={`${t('role')}: ${row.email}`} value={row.role} disabled={busyUser === row.id || row.id === currentUser?.id} onChange={(event) => updateRole(row, event.target.value)}><option value="student">{t('student')}</option><option value="admin">{t('admin')}</option></select></td>
          <td><span className={`table-status ${row.account_status === 'suspended' ? 'draft' : 'published'}`}>{t(row.account_status)}</span></td>
          <td>{formatDate(row.created_at)}</td><td>{formatDate(row.last_sign_in_at)}</td>
          <td className="table-actions"><button className="btn btn-outline btn-small" disabled={busyUser === row.id || row.role !== 'student' || row.id === currentUser?.id} onClick={() => updateStatus(row)}>{row.account_status === 'suspended' ? t('reactivate') : t('suspend')}</button><button className="icon-btn" aria-label={`${t('viewProfile')}: ${row.email}`} onClick={() => setSelectedUser(row)}><UserRound size={15} /></button></td>
        </tr>)}</tbody>
      </table>
      {loading && <div className="empty-state">{t('loading')}</div>}
      {!loading && !rows.length && !loadError && <div className="empty-state">{t('noResults')}</div>}
    </div>
    <div className="admin-pagination"><span>{total ? `${page * PAGE_SIZE + 1}–${Math.min((page + 1) * PAGE_SIZE, total)} ${t('of')} ${total}` : t('noResults')}</span><div><button className="btn btn-outline btn-small" disabled={page === 0 || loading} onClick={() => setPage((value) => value - 1)}>{t('previous')}</button><span>{page + 1} / {pageCount}</span><button className="btn btn-outline btn-small" disabled={page + 1 >= pageCount || loading} onClick={() => setPage((value) => value + 1)}>{t('next')}</button></div></div>

    {selectedUser && <div className="modal-backdrop" onMouseDown={(event) => { if (event.target === event.currentTarget) setSelectedUser(null) }}>
      <section className="admin-modal card user-detail-modal" role="dialog" aria-modal="true" aria-labelledby="user-detail-title">
        <div className="modal-heading"><div><h2 id="user-detail-title">{selectedUser.full_name || t('student')}</h2><p>{selectedUser.email}</p></div><button className="icon-btn" onClick={() => setSelectedUser(null)} aria-label={t('close')}><X size={18} /></button></div>
        <div className="user-detail-meta"><span><strong>{t('role')}</strong>{t(selectedUser.role)}</span><span><strong>{t('registered')}</strong>{formatDate(selectedUser.created_at)}</span><span><strong>{t('lastLogin')}</strong>{formatDate(selectedUser.last_sign_in_at)}</span><span><strong>{t('accountStatus')}</strong>{t(selectedUser.account_status)}</span></div>
        {detailsLoading && <div className="empty-state">{t('loading')}</div>}
        {detailsError && <div className="notice-banner admin-error" role="alert">{detailsError}</div>}
        {details && <>
          <section className="user-detail-section"><h3>{t('enrolledCourses')} ({details.enrollments.length})</h3>{details.enrollments.length ? details.enrollments.map((item) => <p key={item.id}>{item.courses?.title || t('course')} <small>{formatDate(item.enrolled_at)}</small></p>) : <p>{t('noEnrollments')}</p>}</section>
          <section className="user-detail-section"><h3>{t('learningProgress')} ({details.progressCount})</h3>{details.progressCount > 10 && <small className="muted">{t('latestTenShown')}</small>}{details.progress.length ? details.progress.slice(0, 10).map((item) => <p key={item.id}>{item.lessons?.courses?.title || t('course')} · {item.lessons?.title}<small>{formatDate(item.completed_at)}</small></p>) : <p>{t('noProgress')}</p>}</section>
          <section className="user-detail-section"><h3>{t('quizResults')} ({details.attemptCount})</h3>{details.attemptCount > 10 && <small className="muted">{t('latestTenShown')}</small>}{details.attempts.length ? details.attempts.slice(0, 10).map((item) => <p key={item.id}>{item.quizzes?.courses?.title || t('course')} · {item.quizzes?.title} — {item.score}% ({item.passed ? t('passed') : t('notPassed')})<small>{formatDate(item.submitted_at)}</small></p>) : <p>{t('noQuizResults')}</p>}</section>
        </>}
      </section>
    </div>}
  </div>
}
