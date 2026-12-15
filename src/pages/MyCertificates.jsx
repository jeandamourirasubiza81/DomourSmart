import { Award, Download, ExternalLink, LockKeyhole } from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import toast from 'react-hot-toast'
import { useLanguage } from '../context/LanguageContext'
import { downloadCertificate, getMyCertificates, requestCertificate } from '../services/certificateService'
import { getStudentLearning } from '../services/courseService'
import { getStudentAttempts } from '../services/quizService'
import { useAuth } from '../context/AuthContext'
import { requireSupabase, supabaseConfigured } from '../services/supabase'

export default function MyCertificates() {
  const { t, language } = useLanguage()
  const { user } = useAuth()
  const [certificates, setCertificates] = useState([])
  const [learning, setLearning] = useState([])
  const [requests, setRequests] = useState([])
  const [attempts, setAttempts] = useState([])
  const [busy, setBusy] = useState('')
  const [loading, setLoading] = useState(true)
  useEffect(() => {
    if (!supabaseConfigured || !user) { setLoading(false); return }
    let active = true
    Promise.all([getMyCertificates(), getStudentLearning(user.id, language), requireRequests(), getStudentAttempts(user.id, language)]).then(([certs, courses, pending, quizAttempts]) => { if (active) { setCertificates(certs); setLearning(courses); setRequests(pending); setAttempts(quizAttempts) } })
      .catch((error) => toast.error(error.message || t('error'))).finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [user, language, t])
  const request = async (courseId, level) => {
    const requestKey = `${courseId}:${level}`
    setBusy(requestKey)
    try {
      await requestCertificate(courseId, level)
      const data = await requireRequests()
      setRequests(data || [])
      toast.success(t('submitRequest'))
    } catch (error) { toast.error(error.message || t('completionRequired')) } finally { setBusy('') }
  }
  if (!supabaseConfigured) return <main className="page-main"><div className="container"><div className="quiz-empty card"><LockKeyhole size={28} /><h1>{t('myCertificates')}</h1><p>{t('setupRequired')}</p></div></div></main>
  const certificateKey = (courseId, level) => `${courseId}:${level}`
  const issuedCourseLevels = new Set(certificates.map((item) => certificateKey(item.course_id, item.level)))
  const requestCourseLevels = new Set(requests.filter((item) => item.status === 'pending').map((item) => certificateKey(item.course_id, item.level)))
  const passedFinalCourseLevels = new Set(attempts
    .filter((attempt) => attempt.passed && attempt.quizzes?.is_final)
    .map((attempt) => certificateKey(attempt.quizzes.course_id, attempt.quizzes.level)))
  return <main className="page-main"><div className="container certificate-page"><span className="eyebrow"><Award size={14} /> {t('certificates')}</span><h1 className="page-title">{t('myCertificates')}</h1><p className="page-subtitle">Official certificates are issued after course completion and administrator approval.</p>
    {loading ? <div className="route-loading">{t('loading')}</div> : <><section className="certificate-list">{certificates.length ? certificates.map((cert) => <article className="certificate-card card" key={cert.certificate_number}><div className="certificate-emblem"><Award size={26} /></div><div className="certificate-info"><span className="certificate-status"><i /> {t('approved')}</span><h2>{cert.course_title} · {cert.level}</h2><p>Completed {new Date(cert.completed_at).toLocaleDateString()} · Issued {new Date(cert.issued_at).toLocaleDateString()} · ID: {cert.certificate_number}</p></div><div className="certificate-actions"><button className="btn btn-primary btn-small" onClick={() => downloadCertificate({ certificate_number: cert.certificate_number })}><Download size={15} /> Download PDF</button><Link className="icon-btn" to={`/verify-certificate?id=${encodeURIComponent(cert.certificate_number)}`} title={t('verifyCertificate')}><ExternalLink size={16} /></Link></div></article>) : <div className="card empty-state"><Award size={25} /><p>{t('noResults')}</p></div>}</section>
    <section className="eligible-section"><h2>{t('courseCompletion')}</h2><p>{t('completionRequired')}</p>{learning.length ? learning.flatMap((item) => (item.levelProgress || [])
      .filter((level) => level.lessonCount > 0 && !issuedCourseLevels.has(certificateKey(item.course_id, level.name)) && !requestCourseLevels.has(certificateKey(item.course_id, level.name)))
      .map((level) => {
        const eligible = level.complete && passedFinalCourseLevels.has(certificateKey(item.course_id, level.name))
        const previousRequest = requests.find((requestItem) => requestItem.course_id === item.course_id && requestItem.level === level.name)
        const requestKey = certificateKey(item.course_id, level.name)
        return <div className="eligible-course card" key={requestKey}><span><strong>{item.course?.title} · {level.name}</strong><small>{level.completedCount}/{level.lessonCount} {t('lessons')} · {previousRequest?.status === 'rejected' ? t('rejected') : eligible ? t('eligibleForCertificate') : t('completionRequired')}</small></span>{eligible ? <button className="btn btn-outline btn-small" disabled={busy === requestKey} onClick={() => request(item.course_id, level.name)}>{busy === requestKey ? t('loading') : t('submitRequest')}</button> : <LockKeyhole size={17} aria-label={t('completionRequired')} />}</div>
      })) : <div className="eligible-course card"><span>{t('setupRequired')}</span><Link to="/courses">{t('exploreCourses')}</Link></div>}</section>
      {requests.length > 0 && <section className="eligible-section"><h2>{t('certificateRequests')}</h2>{requests.map((item) => <div className="eligible-course card" key={item.id}><span><strong>{item.course_title} · {item.level}</strong><small>{new Date(item.created_at).toLocaleDateString()}</small></span><span className={`request-status ${item.status}`}>{t(item.status === 'pending' ? 'pendingReview' : item.status)}</span></div>)}</section>}
    </>}
  </div></main>
}

async function requireRequests() {
  const { data, error } = await requireSupabase().rpc('get_my_certificate_requests')
  if (error) throw error
  return data
}
