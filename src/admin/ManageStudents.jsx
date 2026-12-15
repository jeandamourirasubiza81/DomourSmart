import { useEffect, useState } from 'react'
import { Search, Users } from 'lucide-react'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

export default function ManageStudents() {
  const { t } = useLanguage()
  const [students, setStudents] = useState([])
  const [search, setSearch] = useState('')
  useEffect(() => {
    let active = true
    const load = async () => {
      const client = requireSupabase()
      const [
        { data: profiles, error: profileError },
        { data: enrollments, error: enrollmentError },
        { data: progress, error: progressError },
      ] = await Promise.all([
        client.from('profiles').select('id,full_name,role,created_at').eq('role', 'student').order('created_at', { ascending: false }),
        client.from('enrollments').select('student_id'),
        client.from('lesson_progress').select('student_id').not('completed_at', 'is', null),
      ])
      if (profileError) throw profileError
      if (enrollmentError) throw enrollmentError
      if (progressError) throw progressError
      const enrollmentCounts = new Map()
      const progressCounts = new Map()
      for (const row of enrollments) enrollmentCounts.set(row.student_id, (enrollmentCounts.get(row.student_id) || 0) + 1)
      for (const row of progress) progressCounts.set(row.student_id, (progressCounts.get(row.student_id) || 0) + 1)
      if (active) setStudents(profiles.map((profile) => ({
        ...profile,
        courseCount: enrollmentCounts.get(profile.id) || 0,
        completedLessons: progressCounts.get(profile.id) || 0,
      })))
    }
    load().catch((error) => { if (active) toast.error(error.message || t('error')) })
    return () => { active = false }
  }, [t])
  const visible = students.filter((student) => student.full_name?.toLowerCase().includes(search.toLowerCase()))
  return <div className="admin-page"><div className="admin-page-heading"><div><span className="eyebrow"><Users size={14} /> {t('admin')}</span><h1 className="page-title">{t('manageStudents')}</h1><p className="page-subtitle">Review student enrollment and completed lesson totals.</p></div><span className="tag">{students.length} students</span></div><label className="search-field admin-search"><Search size={17} /><input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search students..." /></label><div className="admin-table-wrap card"><table className="admin-table"><thead><tr><th>Student</th><th>Role</th><th>Courses</th><th>Lessons completed</th><th>Joined</th></tr></thead><tbody>{visible.map((row) => <tr key={row.id}><td><span className="student-table-name"><i>{row.full_name?.charAt(0) || 'S'}</i><strong>{row.full_name || 'Student'}</strong></span></td><td><span className="table-status published">{t('student')}</span></td><td>{row.courseCount}</td><td>{row.completedLessons}</td><td>{new Date(row.created_at).toLocaleDateString()}</td></tr>)}</tbody></table>{!visible.length && <div className="empty-state">{t('noResults')}</div>}</div></div>
}
