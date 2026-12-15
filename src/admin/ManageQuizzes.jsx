import { useEffect, useState } from 'react'
import { Pencil, Plus, Trash2 } from 'lucide-react'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

const exampleQuestions = [{
  prompt: 'What is the purpose of this skill?',
  options: ['To solve a problem', 'To create a problem', 'None of these'],
  correct_option: 0,
  question_type: 'multiple_choice',
}]

const blankForm = {
  course_id: '',
  section_id: '',
  level: 'Beginner',
  is_final: false,
  title: '',
  title_rw: '',
  passing_score: 70,
  questions: JSON.stringify(exampleQuestions, null, 2),
  practical_tasks: '[]',
  published: false,
}

function parseArray(value, label) {
  let parsed
  try { parsed = JSON.parse(value) } catch { throw new Error(`${label} must be valid JSON.`) }
  if (!Array.isArray(parsed)) throw new Error(`${label} must be a JSON array.`)
  return parsed
}

function validQuestion(question) {
  if (!question || typeof question.prompt !== 'string' || !question.prompt.trim()
    || !Array.isArray(question.options) || question.options.length < 2
    || !question.options.every((option) => typeof option === 'string' && option.trim())
    || !Number.isInteger(question.correct_option) || question.correct_option < 0
    || question.correct_option >= question.options.length
    || !['multiple_choice', 'true_false'].includes(question.question_type || 'multiple_choice')) return false
  if (question.question_type === 'true_false' && question.options.length !== 2) return false
  return question.options_rw === undefined
    || (Array.isArray(question.options_rw) && question.options_rw.length === question.options.length)
}

export default function ManageQuizzes() {
  const { t } = useLanguage()
  const [courses, setCourses] = useState([])
  const [sections, setSections] = useState([])
  const [rows, setRows] = useState([])
  const [editing, setEditing] = useState(null)
  const [form, setForm] = useState(blankForm)
  const [busy, setBusy] = useState(false)

  const load = async () => {
    const [
      { data: courseRows, error: courseError },
      { data: sectionRows, error: sectionError },
      { data: quizRows, error: quizError },
    ] = await Promise.all([
      requireSupabase().from('courses').select('id,title').order('title'),
      requireSupabase().from('course_sections').select('id,course_id,title,level').order('position'),
      requireSupabase().from('quizzes')
        .select('id,course_id,title,title_rw,section_id,is_final,level,published,passing_score,practical_tasks,courses(title),questions(id)')
        .order('created_at', { ascending: false }),
    ])
    if (courseError) throw courseError
    if (sectionError) throw sectionError
    if (quizError) throw quizError
    setCourses(courseRows)
    setSections(sectionRows)
    setRows(quizRows)
    if (!form.course_id && courseRows[0]) {
      const firstSection = sectionRows.find((section) => section.course_id === courseRows[0].id)
      setForm((previous) => ({
        ...previous,
        course_id: courseRows[0].id,
        section_id: firstSection?.id || '',
        level: firstSection?.level || 'Beginner',
      }))
    }
  }

  useEffect(() => { load().catch((error) => toast.error(error.message || t('error'))) }, [])

  const create = async (event) => {
    event.preventDefault()
    let questions
    let practicalTasks
    try {
      questions = parseArray(form.questions, 'Questions')
      practicalTasks = parseArray(form.practical_tasks, 'Practical tasks')
    } catch (error) {
      toast.error(error.message)
      return
    }
    if (!questions.length || questions.some((question) => !validQuestion(question))) {
      toast.error('Each question needs a prompt, at least two matching options, a valid answer index, and a supported question_type.')
      return
    }
    if (practicalTasks.some((task) => !task || typeof task.prompt !== 'string' || !task.prompt.trim())) {
      toast.error('Each practical task needs a prompt.')
      return
    }

    setBusy(true)
    try {
      if (editing) {
        const { error } = await requireSupabase().from('quizzes')
          .update({
            title: form.title.trim(),
            title_rw: form.title_rw.trim() || null,
            section_id: form.is_final ? null : form.section_id || null,
            level: form.is_final ? form.level : sections.find((section) => section.id === form.section_id)?.level || 'Beginner',
            is_final: form.is_final,
            passing_score: Number(form.passing_score),
            practical_tasks: practicalTasks,
            published: form.published,
          })
          .eq('id', editing)
        if (error) throw error
        const { error: questionError } = await requireSupabase().rpc('admin_replace_quiz_questions', {
          p_quiz_id: editing,
          p_questions: questions,
        })
        if (questionError) throw questionError
        setEditing(null)
        await load()
        toast.success('Quiz updated.')
        return
      }

      const { data: quiz, error } = await requireSupabase().from('quizzes').insert({
        course_id: form.course_id,
        section_id: form.is_final ? null : form.section_id || null,
        level: form.is_final ? form.level : sections.find((section) => section.id === form.section_id)?.level || 'Beginner',
        is_final: form.is_final,
        title: form.title.trim(),
        title_rw: form.title_rw.trim() || null,
        passing_score: Number(form.passing_score),
        practical_tasks: practicalTasks,
        published: form.published,
      }).select('id').single()
      if (error) throw error
      const { error: questionError } = await requireSupabase().rpc('admin_replace_quiz_questions', {
        p_quiz_id: quiz.id,
        p_questions: questions,
      })
      if (questionError) {
        const { error: cleanupError } = await requireSupabase().from('quizzes').delete().eq('id', quiz.id)
        if (cleanupError) throw new Error(`${questionError.message} Quiz cleanup also failed: ${cleanupError.message}`)
        throw questionError
      }
      await load()
      setForm((previous) => ({ ...previous, title: '', title_rw: '' }))
      toast.success('Quiz created.')
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const remove = async (id) => {
    if (!window.confirm('Delete this quiz and its questions?')) return
    try {
      const { error } = await requireSupabase().from('quizzes').delete().eq('id', id)
      if (error) throw error
      await load()
    } catch (error) {
      toast.error(error.message || t('error'))
    }
  }

  const edit = async (quiz) => {
    try {
      const { data: questions, error } = await requireSupabase().rpc('admin_get_quiz_questions', { p_quiz_id: quiz.id })
      if (error) throw error
      setEditing(quiz.id)
      setForm({
        course_id: quiz.course_id,
        section_id: quiz.section_id || '',
        level: quiz.level || 'Beginner',
        is_final: quiz.is_final,
        title: quiz.title,
        title_rw: quiz.title_rw || '',
        passing_score: quiz.passing_score,
        questions: JSON.stringify(questions || [], null, 2),
        practical_tasks: JSON.stringify(quiz.practical_tasks || [], null, 2),
        published: quiz.published,
      })
      window.scrollTo({ top: 0, behavior: 'smooth' })
    } catch (error) {
      toast.error(error.message || t('error'))
    }
  }

  const cancelEdit = () => {
    const firstCourse = courses[0]
    setEditing(null)
    setForm({
      ...blankForm,
      course_id: firstCourse?.id || '',
      section_id: sections.find((section) => section.course_id === firstCourse?.id)?.id || '',
    })
  }

  return <div className="admin-page">
    <div className="admin-page-heading"><div><span className="eyebrow">{t('admin')}</span><h1 className="page-title">{t('manageQuizzes')}</h1><p className="page-subtitle">Create course exams and configure automatic grading.</p></div></div>
    <form className="lesson-create card" onSubmit={create}>
      <h2>{editing ? <Pencil size={17} /> : <Plus size={18} />} {editing ? 'Edit quiz' : 'Create a quiz'}</h2>
      <div className="form-two">
        <div className="field"><label>Quiz title (English)</label><input className="form-control" value={form.title} onChange={(event) => setForm({ ...form, title: event.target.value })} required /></div>
        <div className="field"><label>Quiz title (Kinyarwanda)</label><input className="form-control" value={form.title_rw} onChange={(event) => setForm({ ...form, title_rw: event.target.value })} /></div>
      </div>
      <div className="form-two">
        <div className="field"><label>Course</label><select className="form-control" value={form.course_id} onChange={(event) => {
          const section = sections.find((item) => item.course_id === event.target.value)
          setForm({ ...form, course_id: event.target.value, section_id: section?.id || '', level: section?.level || 'Beginner' })
        }} required disabled={Boolean(editing)}>{courses.map((course) => <option value={course.id} key={course.id}>{course.title}</option>)}</select></div>
        <div className="field"><label>Assessment type</label><select className="form-control" value={form.is_final ? 'final' : 'section'} onChange={(event) => setForm({ ...form, is_final: event.target.value === 'final' })}><option value="section">{t('sectionQuiz')}</option><option value="final">{t('finalAssessment')}</option></select></div>
      </div>
      {!form.is_final
        ? <div className="field"><label>Course module</label><select className="form-control" value={form.section_id} onChange={(event) => {
          const section = sections.find((item) => item.id === event.target.value)
          setForm({ ...form, section_id: event.target.value, level: section?.level || 'Beginner' })
        }} required>{sections.filter((section) => section.course_id === form.course_id).map((section) => <option value={section.id} key={section.id}>{section.level} · {section.title}</option>)}</select></div>
        : <div className="field"><label>Assessment level</label><select className="form-control" value={form.level} onChange={(event) => setForm({ ...form, level: event.target.value })}>{['Beginner', 'Intermediate', 'Advanced'].map((level) => <option key={level}>{level}</option>)}</select></div>}
      <div className="field"><label>Passing score (%)</label><input className="form-control" type="number" min="1" max="100" value={form.passing_score} onChange={(event) => setForm({ ...form, passing_score: event.target.value })} /></div>
      <div className="field"><label>Questions (JSON)</label><textarea className="form-control code-input" rows="10" value={form.questions} onChange={(event) => setForm({ ...form, questions: event.target.value })} /><small className="muted">Each item: prompt, options, correct_option (zero-based), question_type (multiple_choice or true_false). Optional: prompt_rw, options_rw, explanation, explanation_rw.</small></div>
      <div className="field"><label>Practical tasks (JSON array)</label><textarea className="form-control code-input" rows="6" value={form.practical_tasks} onChange={(event) => setForm({ ...form, practical_tasks: event.target.value })} /><small className="muted">Each task should include a title and prompt. Students submit this work with the assessment; it is saved but not included in the automatic score.</small></div>
      <label className="checkbox-line"><input type="checkbox" checked={form.published} onChange={(event) => setForm({ ...form, published: event.target.checked })} /> Publish quiz to enrolled students</label>
      <div className="modal-actions">{editing && <button className="btn btn-outline" type="button" onClick={cancelEdit}>Cancel</button>}<button className="btn btn-primary" disabled={busy || !courses.length}>{busy ? t('loading') : editing ? 'Save changes' : 'Create quiz'}</button></div>
    </form>
    <div className="admin-table-wrap card"><table className="admin-table"><thead><tr><th>Quiz</th><th>Course</th><th>Level</th><th>Type</th><th>Questions</th><th>Status</th><th /></tr></thead><tbody>{rows.map((row) => <tr key={row.id}><td><strong>{row.title}</strong><small>Pass mark {row.passing_score}%</small></td><td>{row.courses?.title}</td><td>{row.level}</td><td>{row.is_final ? t('finalAssessment') : t('sectionQuiz')}</td><td>{row.questions?.length || 0}</td><td><span className={`table-status ${row.published ? 'published' : 'draft'}`}>{row.published ? 'Published' : 'Draft'}</span></td><td className="table-actions"><button className="icon-btn" onClick={() => edit(row)} title="Edit quiz"><Pencil size={15} /></button><button className="icon-btn danger" onClick={() => remove(row.id)} title="Delete quiz"><Trash2 size={15} /></button></td></tr>)}</tbody></table>{!rows.length && <div className="empty-state">{t('noResults')}</div>}</div>
  </div>
}
