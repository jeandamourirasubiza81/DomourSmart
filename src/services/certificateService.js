import { jsPDF } from 'jspdf'
import { requireSupabase } from './supabase'

export async function getMyCertificates() {
  const { data, error } = await requireSupabase().rpc('get_my_certificates')
  if (error) throw error
  return data
}

export async function requestCertificate(courseId, level) {
  const { data, error } = await requireSupabase().rpc('request_course_certificate', { p_course_id: courseId, p_level: level })
  if (error) throw error
  return data
}

export async function getCertificateByNumber(certificateNumber) {
  const { data, error } = await requireSupabase().rpc('verify_certificate', { p_certificate_number: certificateNumber.trim() })
  if (error) throw error
  return data?.[0] || null
}

export async function downloadCertificate(certificate) {
  const { data, error } = await requireSupabase().rpc('get_my_certificates')
  if (error) throw error
  const verified = data.find((item) => item.certificate_number === certificate.certificate_number)
  if (!verified) throw new Error('This approved certificate could not be verified for your account.')
  const pdf = new jsPDF({ orientation: 'landscape', unit: 'mm', format: 'a4' })
  pdf.setFillColor(248, 249, 252)
  pdf.rect(0, 0, 297, 210, 'F')
  pdf.setDrawColor(101, 88, 211)
  pdf.setLineWidth(1.3)
  pdf.rect(12, 12, 273, 186)
  pdf.setTextColor(101, 88, 211)
  pdf.setFont('helvetica', 'bold')
  pdf.setFontSize(15)
  pdf.text('SMART ACADEMY', 148.5, 43, { align: 'center' })
  pdf.setTextColor(23, 32, 51)
  pdf.setFontSize(29)
  pdf.text('Certificate of Completion', 148.5, 70, { align: 'center' })
  pdf.setFont('helvetica', 'normal')
  pdf.setFontSize(14)
  pdf.text('This certificate is proudly presented to', 148.5, 93, { align: 'center' })
  pdf.setFont('helvetica', 'bold')
  pdf.setFontSize(23)
  pdf.text(verified.student_name, 148.5, 112, { align: 'center' })
  pdf.setFont('helvetica', 'normal')
  pdf.setFontSize(14)
  pdf.text(`for successfully completing the ${verified.level} level of ${verified.course_title}`, 148.5, 130, { align: 'center' })
  pdf.setFontSize(10)
  pdf.text(`Completed ${new Date(verified.completed_at).toLocaleDateString()}  -  Issued ${new Date(verified.issued_at).toLocaleDateString()}`, 148.5, 157, { align: 'center' })
  pdf.text(`Certificate ID: ${verified.certificate_number}`, 148.5, 167, { align: 'center' })
  pdf.text('Approved by Smart Academy Administration', 148.5, 177, { align: 'center' })
  pdf.text(`${window.location.origin}/verify-certificate?id=${encodeURIComponent(verified.certificate_number)}`, 148.5, 188, { align: 'center' })
  pdf.save(`smart-academy-${verified.certificate_number}.pdf`)
}
