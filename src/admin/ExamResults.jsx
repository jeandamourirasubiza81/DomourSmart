import { useEffect, useState } from 'react'
import { CheckCircle2, Search } from 'lucide-react'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

export default function ExamResults() {
  const { t } = useLanguage()
  const [rows, setRows] = useState([])
  const [search, setSearch] = useState('')
  useEffect(() => {
    requireSupabase().from('quiz_attempts').select('id,score,passed,submitted_at,profiles(full_name),quizzes(title,courses(title))').order('submitted_at', { ascending: false })
      .then(({ data, error }) => { if (error) toast.error(error.message || t('error')); else setRows(data) })
  }, [])
  const visible = rows.filter((row) => `${row.profiles?.full_name} ${row.quizzes?.title} ${row.quizzes?.courses?.title}`.toLowerCase().includes(search.toLowerCase()))
  return <div className="admin-page"><div className="admin-page-heading"><div><span className="eyebrow"><CheckCircle2 size={14} /> {t('admin')}</span><h1 className="page-title">{t('examResults')}</h1><p className="page-subtitle">Review automatically graded student assessments.</p></div><span className="tag">{rows.length} attempts</span></div><label className="search-field admin-search"><Search size={17} /><input placeholder="Search learner, quiz, or course..." value={search} onChange={(e) => setSearch(e.target.value)} /></label><div className="admin-table-wrap card"><table className="admin-table"><thead><tr><th>Student</th><th>Assessment</th><th>Course</th><th>Score</th><th>Result</th><th>Date</th></tr></thead><tbody>{visible.map((row) => <tr key={row.id}><td><strong>{row.profiles?.full_name || 'Student'}</strong></td><td>{row.quizzes?.title}</td><td>{row.quizzes?.courses?.title}</td><td><strong>{row.score}%</strong></td><td><span className={`table-status ${row.passed ? 'published' : 'draft'}`}>{row.passed ? 'Passed' : 'Not passed'}</span></td><td>{new Date(row.submitted_at).toLocaleDateString()}</td></tr>)}</tbody></table>{!visible.length && <div className="empty-state">{t('noResults')}</div>}</div></div>
}
