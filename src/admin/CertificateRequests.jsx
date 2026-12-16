import { useEffect, useState } from 'react'
import { Award, Check, CheckCircle2, Eye, Printer, X } from 'lucide-react'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

export default function CertificateRequests() {
  const { t } = useLanguage()
  const [rows, setRows] = useState([])
  const [busy, setBusy] = useState('')
  const [selectedCert, setSelectedCert] = useState(null)

  const load = async () => {
    const supabase = requireSupabase()

    const { data: requests, error: reqError } = await supabase
      .from('certificate_requests')
      .select('id,student_id,course_id,status,created_at,courses(title,difficulty),certificates(certificate_number)')
      .order('created_at', { ascending: false })

    if (reqError) throw reqError

    const list = requests || []
    const studentIds = [...new Set(list.map((item) => item.student_id).filter(Boolean))]

    let profileMap = new Map()
    if (studentIds.length > 0) {
      const { data: profilesData, error: profError } = await supabase
        .from('profiles')
        .select('id,full_name')
        .in('id', studentIds)

      if (profError) throw profError
      profileMap = new Map((profilesData || []).map((p) => [p.id, p]))
    }

    const enriched = list.map((item) => ({
      ...item,
      level: item.level || item.courses?.difficulty || 'General',
      profiles: profileMap.get(item.student_id) || null,
    }))

    setRows(enriched)
  }

  useEffect(() => {
    load().catch((error) => toast.error(error.message || t('error')))
  }, [])

  const review = async (id, decision) => {
    setBusy(id)
    try {
      const { error } = await requireSupabase().rpc(
        decision === 'approved'
          ? 'approve_certificate_request'
          : 'reject_certificate_request',
        { p_request_id: id }
      )
      if (error) throw error
      await load()
      toast.success(
        decision === 'approved'
          ? 'Certificate approved and issued.'
          : 'Request rejected.'
      )
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy('')
    }
  }

  const openCertificateModal = (row) => {
    const certObj = Array.isArray(row.certificates)
      ? row.certificates[0]
      : row.certificates

    const formattedDate = row.created_at
      ? new Date(row.created_at).toLocaleDateString('en-US', {
          year: 'numeric',
          month: 'long',
          day: 'numeric',
        })
      : new Date().toLocaleDateString('en-US', {
          year: 'numeric',
          month: 'long',
          day: 'numeric',
        })

    const certId =
      certObj?.certificate_number ||
      `CERT-${String(row.id).slice(0, 8).toUpperCase()}`

    setSelectedCert({
      id: certId,
      studentName: row.profiles?.full_name || 'Student',
      courseTitle: (row.courses?.title || 'COURSE COMPLETION').toUpperCase(),
      level: row.level || row.courses?.difficulty || 'General',
      issuedDate: formattedDate,
      verifyText: `SMARTACADEMY.ORG/VERIFY/${certId}`,
    })
  }

  return (
    <div className="admin-page">
      <div className="admin-page-heading">
        <div>
          <span className="eyebrow">
            <Award size={14} /> {t('admin')}
          </span>
          <h1 className="page-title">{t('certificateRequests')}</h1>
          <p className="page-subtitle">
            Review eligibility and approve official certificates.
          </p>
        </div>
        <span className="tag">
          {rows.filter((row) => row.status === 'pending').length} awaiting review
        </span>
      </div>

      <div className="admin-table-wrap card">
        <table className="admin-table">
          <thead>
            <tr>
              <th>Student</th>
              <th>Course and level</th>
              <th>Requested</th>
              <th>Status</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {rows.map((row) => {
              const certObj = Array.isArray(row.certificates)
                ? row.certificates[0]
                : row.certificates

              return (
                <tr key={row.id}>
                  <td>
                    <strong>{row.profiles?.full_name || 'Student'}</strong>
                  </td>
                  <td>
                    {row.courses?.title}
                    <small>{row.level}</small>
                  </td>
                  <td>{new Date(row.created_at).toLocaleDateString()}</td>
                  <td>
                    <span
                      className={`table-status ${
                        row.status === 'approved'
                          ? 'published'
                          : row.status === 'rejected'
                          ? 'draft'
                          : 'pending'
                      }`}
                    >
                      {t(
                        row.status === 'pending' ? 'pendingReview' : row.status
                      )}
                    </span>
                    {certObj?.certificate_number && (
                      <small>{certObj.certificate_number}</small>
                    )}
                  </td>
                  <td className="table-actions">
                    {row.status === 'pending' && (
                      <>
                        <button
                          className="btn btn-primary btn-small"
                          disabled={busy === row.id}
                          onClick={() => review(row.id, 'approved')}
                        >
                          <Check size={14} /> {t('approve')}
                        </button>
                        <button
                          className="btn btn-outline btn-small"
                          disabled={busy === row.id}
                          onClick={() => review(row.id, 'rejected')}
                        >
                          <X size={14} /> {t('reject')}
                        </button>
                      </>
                    )}

                    {row.status === 'approved' && (
                      <button
                        type="button"
                        className="btn btn-outline btn-small"
                        onClick={() => openCertificateModal(row)}
                      >
                        <Eye size={14} /> Certificate
                      </button>
                    )}
                  </td>
                </tr>
              )
            })}
          </tbody>
        </table>
        {!rows.length && <div className="empty-state">{t('noResults')}</div>}
      </div>

      {selectedCert && (
        <div
          className="cert-modal-backdrop"
          role="dialog"
          aria-modal="true"
          onClick={() => setSelectedCert(null)}
        >
          <div
            className="cert-modal-panel"
            onClick={(event) => event.stopPropagation()}
          >
            <div className="cert-modal-actions no-print">
              <button
                type="button"
                className="btn btn-primary btn-small"
                onClick={() => window.print()}
              >
                <Printer size={15} /> Print / Save PDF
              </button>
              <button
                type="button"
                className="btn btn-outline btn-small"
                onClick={() => setSelectedCert(null)}
              >
                <X size={15} /> Close
              </button>
            </div>

            <article className="cert-document">
              <div className="cert-document-border">
                <div className="cert-top-bar">
                  <div className="cert-org">
                    <Award size={26} />
                    <div>
                      <strong>SMARTACADEMY</strong>
                      <span>OFFICIAL CERTIFICATE</span>
                    </div>
                  </div>
                  <div className="cert-meta-right">
                    <div>
                      <small>ISSUE DATE</small>
                      <strong>{selectedCert.issuedDate}</strong>
                    </div>
                    <div>
                      <small>ID</small>
                      <strong>{selectedCert.id}</strong>
                    </div>
                  </div>
                </div>

                <div className="cert-main-content">
                  <div className="cert-title-banner">
                    CERTIFICATE OF COMPLETION
                  </div>
                  <p className="cert-intro">This is to certify that</p>
                  <h2 className="cert-student-name">
                    {selectedCert.studentName}
                  </h2>
                  <p className="cert-completion-text">
                    has successfully completed the course and program requirements
                    in
                  </p>
                  <h3 className="cert-course-title">
                    {selectedCert.courseTitle}
                  </h3>
                  <span className="cert-level-pill">
                    Level: {selectedCert.level}
                  </span>
                </div>

                <div className="cert-bottom-bar">
                  <div className="cert-verification">
                    <span className="cert-verified-tag">
                      <CheckCircle2 size={15} /> VERIFIED
                    </span>
                    <small>{selectedCert.verifyText}</small>
                  </div>

                  <div className="cert-signatory">
                    <div className="cert-sign-line">Academic Director</div>
                    <small>AUTHORIZED SIGNATORY</small>
                    <strong>SMARTACADEMY</strong>
                  </div>
                </div>
              </div>
            </article>
          </div>
        </div>
      )}
    </div>
  )
}
