import { Award, CheckCircle2, Eye, Printer, X } from 'lucide-react'
import { useEffect, useState } from 'react'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

function getOwnerId(row) {
  return row?.user_id || row?.student_id || row?.profile_id || null
}

export default function IssuedCertificates() {
  const { t } = useLanguage()
  const [certificates, setCertificates] = useState([])
  const [loading, setLoading] = useState(true)
  const [selectedCert, setSelectedCert] = useState(null)

  useEffect(() => {
    let active = true

    const loadCertificates = async () => {
      const supabase = requireSupabase()

      const { data: certRows, error: certError } = await supabase
        .from('certificates')
        .select('*, courses(title)')
        .order('issued_at', { ascending: false })
        .limit(200)

      if (certError) throw certError

      const list = certRows || []
      const ownerIds = [
        ...new Set(list.map((item) => getOwnerId(item)).filter(Boolean)),
      ]

      let profileMap = new Map()
      if (ownerIds.length > 0) {
        const { data: profilesData, error: profError } = await supabase
          .from('profiles')
          .select('id, full_name')
          .in('id', ownerIds)

        if (!profError && profilesData) {
          profileMap = new Map(profilesData.map((p) => [p.id, p]))
        }
      }

      const enriched = list.map((item) => {
        const ownerId = getOwnerId(item)
        return {
          ...item,
          profiles: ownerId ? profileMap.get(ownerId) || null : null,
        }
      })

      if (active) setCertificates(enriched)
    }

    loadCertificates()
      .catch((error) => {
        if (active) toast.error(error.message || t('error'))
      })
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => {
      active = false
    }
  }, [t])

  const openCertificateModal = (certificate) => {
    const issueSource = certificate.issued_at || certificate.completed_at
    const formattedDate = issueSource
      ? new Date(issueSource).toLocaleDateString('en-US', {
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
      certificate.certificate_number ||
      `CERT-${String(certificate.id).slice(0, 8).toUpperCase()}`

    setSelectedCert({
      id: certId,
      studentName:
        certificate.profiles?.full_name ||
        certificate.student_name ||
        t('student'),
      courseTitle: (
        certificate.courses?.title ||
        certificate.course_title ||
        'COURSE COMPLETION'
      ).toUpperCase(),
      level: certificate.level || 'General',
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
          <h1 className="page-title">{t('issuedCertificates')}</h1>
          <p className="page-subtitle">{t('issuedCertificatesSummary')}</p>
        </div>
        <span className="tag">
          {certificates.length} {t('certificates')}
        </span>
      </div>

      <div className="admin-table-wrap card">
        <table className="admin-table">
          <thead>
            <tr>
              <th>{t('student')}</th>
              <th>{t('course')}</th>
              <th>{t('level')}</th>
              <th>{t('certificateId')}</th>
              <th>{t('issued')}</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {certificates.map((certificate) => (
              <tr key={certificate.id}>
                <td>
                  <strong>
                    {certificate.profiles?.full_name ||
                      certificate.student_name ||
                      t('student')}
                  </strong>
                </td>
                <td>
                  {certificate.courses?.title ||
                    certificate.course_title ||
                    '—'}
                </td>
                <td>{certificate.level || '—'}</td>
                <td>
                  <code>{certificate.certificate_number}</code>
                </td>
                <td>
                  <time dateTime={certificate.issued_at || ''}>
                    {certificate.issued_at
                      ? new Date(certificate.issued_at).toLocaleDateString()
                      : '—'}
                  </time>
                </td>
                <td className="table-actions">
                  <button
                    type="button"
                    className="btn btn-outline btn-small"
                    onClick={() => openCertificateModal(certificate)}
                  >
                    <Eye size={14} /> Certificate
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {loading && <div className="empty-state">{t('loading')}</div>}
        {!loading && !certificates.length && (
          <div className="empty-state">{t('noResults')}</div>
        )}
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

