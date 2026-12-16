import { useEffect, useState } from 'react'
import { ChevronDown, ChevronUp, Pencil, Plus, Trash2 } from 'lucide-react'
import toast from 'react-hot-toast'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

const blankSection = {
  title: '',
  title_rw: '',
  description: '',
  description_rw: '',
  level: 'Beginner',
  project_title: '',
  project_brief: '',
  project_requirements: '[]',
  project_steps: '[]',
  project_outcomes: '[]',
  project_rubric: '[]',
}

const blankLesson = {
  section_id: '',
  title: '',
  title_rw: '',
  introduction: '',
  definition: '',
  importance: '',
  content: '',
  content_rw: '',
  lesson_summary: '',
  video_url: '',
  resource_url: '',
  duration_minutes: 8,
  lesson_challenge: '',
  published: true,
  learning_objectives: '[]',
  practical_exercises: '[]',
  code_examples: '[]',
  code_explanations: '[]',
  prerequisites: '[]',
  key_terms: '[]',
  worked_examples: '[]',
  step_by_step: '[]',
  common_mistakes: '[]',
  real_world_applications: '[]',
  knowledge_checks: '[]',
  key_takeaways: '[]',
  additional_resources: '[]',
}

const sectionArrays = [
  'project_requirements',
  'project_steps',
  'project_outcomes',
  'project_rubric',
]

const lessonArrays = [
  'learning_objectives',
  'practical_exercises',
  'code_examples',
  'code_explanations',
  'prerequisites',
  'key_terms',
  'worked_examples',
  'step_by_step',
  'common_mistakes',
  'real_world_applications',
  'knowledge_checks',
  'key_takeaways',
  'additional_resources',
]

const lessonFieldLabels = {
  learning_objectives: 'Learning objectives',
  practical_exercises: 'Practical exercises',
  code_examples: 'Code examples',
  code_explanations: 'Code line explanations',
  prerequisites: 'Prerequisites',
  key_terms: 'Important terminology',
  worked_examples: 'Step-by-step examples',
  step_by_step: 'Guided steps',
  common_mistakes: 'Common mistakes',
  real_world_applications: 'Real-world applications',
  knowledge_checks: 'Knowledge check questions and answers',
  key_takeaways: 'Key points to remember',
  additional_resources: 'Additional learning resources',
}

function parseArrays(source, fields) {
  return fields.reduce((result, field) => {
    let value
    try {
      value = JSON.parse(source[field])
    } catch {
      throw new Error(`${field.replaceAll('_', ' ')} must be valid JSON.`)
    }
    if (!Array.isArray(value)) {
      throw new Error(`${field.replaceAll('_', ' ')} must be a JSON array.`)
    }
    result[field] = value
    return result
  }, {})
}

export default function ManageLessons() {
  const { t } = useLanguage()
  const [courses, setCourses] = useState([])
  const [sections, setSections] = useState([])
  const [courseId, setCourseId] = useState('')
  const [rows, setRows] = useState([])
  const [sectionForm, setSectionForm] = useState(blankSection)
  const [editingSection, setEditingSection] = useState(null)
  const [form, setForm] = useState(blankLesson)
  const [editing, setEditing] = useState(null)
  const [busy, setBusy] = useState(false)

  const load = async (targetCourseId = courseId) => {
    if (!targetCourseId) return
    const [{ data: lessons, error: lessonError }, { data: courseSections, error: sectionError }] =
      await Promise.all([
        requireSupabase()
          .from('lessons')
          .select('*')
          .eq('course_id', targetCourseId)
          .order('position', { ascending: true }),
        requireSupabase()
          .from('course_sections')
          .select('*')
          .eq('course_id', targetCourseId)
          .order('position', { ascending: true }),
      ])

    if (lessonError) throw lessonError
    if (sectionError) throw sectionError

    const safeLessons = lessons || []
    const safeSections = courseSections || []

    setRows(safeLessons)
    setSections(safeSections)
    setForm((previous) => ({
      ...previous,
      section_id: safeSections.some((section) => section.id === previous.section_id)
        ? previous.section_id
        : safeSections[0]?.id || '',
    }))
  }

  useEffect(() => {
    let active = true
    requireSupabase()
      .from('courses')
      .select('id,title')
      .order('title')
      .then(({ data, error }) => {
        if (error) throw error
        if (!active) return
        const list = data || []
        setCourses(list)
        setCourseId((prev) => prev || list[0]?.id || '')
      })
      .catch((error) => {
        if (active) toast.error(error.message || t('error'))
      })
    return () => {
      active = false
    }
  }, [t])

  useEffect(() => {
    if (!courseId) return
    load(courseId).catch((error) => toast.error(error.message || t('error')))
  }, [courseId])

  const saveSection = async (event) => {
    event.preventDefault()
    setBusy(true)
    try {
      const sectionData = { ...sectionForm, ...parseArrays(sectionForm, sectionArrays) }
      const request = editingSection
        ? requireSupabase().from('course_sections').update(sectionData).eq('id', editingSection)
        : requireSupabase()
            .from('course_sections')
            .insert({ ...sectionData, course_id: courseId, position: sections.length + 1 })
      const { error } = await request
      if (error) throw error
      setEditingSection(null)
      setSectionForm(blankSection)
      await load(courseId)
      toast.success('Section saved.')
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const saveLesson = async (event) => {
    event.preventDefault()
    setBusy(true)
    try {
      const lessonData = {
        ...form,
        ...parseArrays(form, lessonArrays),
        section_id: form.section_id || null,
      }
      const request = editing
        ? requireSupabase().from('lessons').update(lessonData).eq('id', editing)
        : requireSupabase()
            .from('lessons')
            .insert({ ...lessonData, course_id: courseId, position: rows.length + 1 })
      const { error } = await request
      if (error) throw error
      setEditing(null)
      setForm({ ...blankLesson, section_id: sections[0]?.id || '' })
      await load(courseId)
      toast.success(editing ? 'Lesson updated.' : 'Lesson added.')
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const reorder = async (items, index, direction, rpcName, idField) => {
    const target = index + direction
    if (target < 0 || target >= items.length) return
    if (!courseId) {
      toast.error('Please select a course first.')
      return
    }

    const reordered = [...items]
    ;[reordered[index], reordered[target]] = [reordered[target], reordered[index]]

    setBusy(true)
    try {
      const { error } = await requireSupabase().rpc(rpcName, {
        p_course_id: courseId,
        [idField]: reordered.map((item) => item.id),
      })
      if (error) throw error
      await load(courseId)
      toast.success('Order updated.')
    } catch (error) {
      console.error('Reorder error:', error)
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const removeLesson = async (id) => {
    if (!window.confirm('Delete this lesson?')) return
    setBusy(true)
    try {
      const { error } = await requireSupabase().from('lessons').delete().eq('id', id)
      if (error) throw error
      await load(courseId)
      toast.success('Lesson deleted.')
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const toggleLessonPublished = async (lesson) => {
    setBusy(true)
    try {
      const { error } = await requireSupabase()
        .from('lessons')
        .update({ published: !lesson.published })
        .eq('id', lesson.id)
      if (error) throw error
      await load(courseId)
      toast.success(lesson.published ? 'Lesson unpublished.' : 'Lesson published.')
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const editSection = (section) => {
    const { id, course_id, created_at, updated_at, position, ...editable } = section
    setEditingSection(section.id)
    setSectionForm({
      ...blankSection,
      ...editable,
      project_requirements: JSON.stringify(section.project_requirements || [], null, 2),
      project_steps: JSON.stringify(section.project_steps || [], null, 2),
      project_outcomes: JSON.stringify(section.project_outcomes || [], null, 2),
      project_rubric: JSON.stringify(section.project_rubric || [], null, 2),
    })
  }

  const editLesson = (lesson) => {
    const { id, course_id, created_at, updated_at, position, ...editable } = lesson
    setEditing(lesson.id)
    setForm({
      ...blankLesson,
      ...editable,
      learning_objectives: JSON.stringify(lesson.learning_objectives || [], null, 2),
      practical_exercises: JSON.stringify(lesson.practical_exercises || [], null, 2),
      code_examples: JSON.stringify(lesson.code_examples || [], null, 2),
      code_explanations: JSON.stringify(lesson.code_explanations || [], null, 2),
      prerequisites: JSON.stringify(lesson.prerequisites || [], null, 2),
      key_terms: JSON.stringify(lesson.key_terms || [], null, 2),
      worked_examples: JSON.stringify(lesson.worked_examples || [], null, 2),
      step_by_step: JSON.stringify(lesson.step_by_step || [], null, 2),
      common_mistakes: JSON.stringify(lesson.common_mistakes || [], null, 2),
      real_world_applications: JSON.stringify(lesson.real_world_applications || [], null, 2),
      knowledge_checks: JSON.stringify(lesson.knowledge_checks || [], null, 2),
      key_takeaways: JSON.stringify(lesson.key_takeaways || [], null, 2),
      additional_resources: JSON.stringify(lesson.additional_resources || [], null, 2),
    })
    window.scrollTo({ top: 0, behavior: 'smooth' })
  }

  return (
    <div className="admin-page">
      <div className="admin-page-heading">
        <div>
          <span className="eyebrow">{t('admin')}</span>
          <h1 className="page-title">{t('manageLessons')}</h1>
          <p className="page-subtitle">
            Organize course levels, modules, lesson content, and projects.
          </p>
        </div>
      </div>

      <div className="admin-filter-row">
        <label>
          Course
          <select
            className="form-control"
            value={courseId}
            onChange={(event) => setCourseId(event.target.value)}
            disabled={Boolean(editing)}
          >
            {courses.map((course) => (
              <option key={course.id} value={course.id}>
                {course.title}
              </option>
            ))}
          </select>
        </label>
      </div>

      {courseId && (
        <form className="lesson-create card" onSubmit={saveSection}>
          <h2>
            <Plus size={18} /> {editingSection ? 'Edit course module' : 'Add a course module'}
          </h2>
          <div className="form-two">
            <div className="field">
              <label>Learning level</label>
              <select
                className="form-control"
                value={sectionForm.level}
                onChange={(event) => setSectionForm({ ...sectionForm, level: event.target.value })}
              >
                {['Beginner', 'Intermediate', 'Advanced'].map((level) => (
                  <option key={level}>{level}</option>
                ))}
              </select>
            </div>
            <div className="field">
              <label>Module title (English)</label>
              <input
                className="form-control"
                required
                value={sectionForm.title}
                onChange={(event) => setSectionForm({ ...sectionForm, title: event.target.value })}
              />
            </div>
          </div>

          <div className="form-two">
            <div className="field">
              <label>Module title (Kinyarwanda)</label>
              <input
                className="form-control"
                required
                value={sectionForm.title_rw}
                onChange={(event) =>
                  setSectionForm({ ...sectionForm, title_rw: event.target.value })
                }
              />
            </div>
            <div className="field">
              <label>Module description</label>
              <textarea
                className="form-control"
                rows="3"
                value={sectionForm.description}
                onChange={(event) =>
                  setSectionForm({ ...sectionForm, description: event.target.value })
                }
              />
            </div>
          </div>

          <div className="form-two">
            <div className="field">
              <label>Project title</label>
              <input
                className="form-control"
                value={sectionForm.project_title}
                onChange={(event) =>
                  setSectionForm({ ...sectionForm, project_title: event.target.value })
                }
              />
            </div>
            <div className="field">
              <label>Project brief</label>
              <textarea
                className="form-control"
                rows="3"
                value={sectionForm.project_brief}
                onChange={(event) =>
                  setSectionForm({ ...sectionForm, project_brief: event.target.value })
                }
              />
            </div>
          </div>

          <div className="form-two">
            {sectionArrays.map((field) => (
              <div className="field" key={field}>
                <label>{field.replaceAll('_', ' ')} (JSON array)</label>
                <textarea
                  className="form-control code-input"
                  rows="4"
                  value={sectionForm[field]}
                  onChange={(event) =>
                    setSectionForm({ ...sectionForm, [field]: event.target.value })
                  }
                />
              </div>
            ))}
          </div>

          <div className="modal-actions">
            {editingSection && (
              <button
                className="btn btn-outline"
                type="button"
                onClick={() => {
                  setEditingSection(null)
                  setSectionForm(blankSection)
                }}
              >
                Cancel
              </button>
            )}
            <button className="btn btn-primary" disabled={busy}>
              {busy ? t('loading') : editingSection ? 'Save module' : 'Add module'}
            </button>
          </div>
        </form>
      )}

      {sections.length > 0 && (
        <div className="admin-table-wrap card">
          <table className="admin-table">
            <thead>
              <tr>
                <th>Position</th>
                <th>Level</th>
                <th>Module</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {sections.map((section, index) => (
                <tr key={section.id}>
                  <td>{section.position}</td>
                  <td>{section.level || 'Beginner'}</td>
                  <td>
                    <strong>{section.title}</strong>
                    <small>{section.description}</small>
                  </td>
                  <td className="table-actions">
                    <button
                      className="icon-btn"
                      disabled={busy || index === 0}
                      onClick={() =>
                        reorder(sections, index, -1, 'reorder_course_sections', 'p_section_ids')
                      }
                      title="Move module up"
                    >
                      <ChevronUp size={15} />
                    </button>
                    <button
                      className="icon-btn"
                      disabled={busy || index === sections.length - 1}
                      onClick={() =>
                        reorder(sections, index, 1, 'reorder_course_sections', 'p_section_ids')
                      }
                      title="Move module down"
                    >
                      <ChevronDown size={15} />
                    </button>
                    <button
                      className="icon-btn"
                      onClick={() => editSection(section)}
                      title="Edit module"
                    >
                      <Pencil size={15} />
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {courseId && (
        <form className="lesson-create card" onSubmit={saveLesson}>
          <h2>
            {editing ? <Pencil size={17} /> : <Plus size={18} />}{' '}
            {editing ? 'Edit lesson' : 'Add a lesson'}
          </h2>
          <div className="form-two">
            <div className="field">
              <label>Course module</label>
              <select
                className="form-control"
                value={form.section_id}
                onChange={(event) => setForm({ ...form, section_id: event.target.value })}
              >
                <option value="">No module</option>
                {sections.map((section) => (
                  <option value={section.id} key={section.id}>
                    {section.level || 'Beginner'} · {section.title}
                  </option>
                ))}
              </select>
            </div>
            <div className="field">
              <label>Duration (minutes)</label>
              <input
                type="number"
                className="form-control"
                min="1"
                value={form.duration_minutes}
                onChange={(event) =>
                  setForm({ ...form, duration_minutes: Number(event.target.value) })
                }
              />
            </div>
          </div>

          <div className="form-two">
            <div className="field">
              <label>Lesson title (English)</label>
              <input
                className="form-control"
                required
                value={form.title}
                onChange={(event) => setForm({ ...form, title: event.target.value })}
              />
            </div>
            <div className="field">
              <label>Lesson title (Kinyarwanda)</label>
              <input
                className="form-control"
                value={form.title_rw}
                onChange={(event) => setForm({ ...form, title_rw: event.target.value })}
              />
            </div>
          </div>

          <div className="form-two">
            <div className="field">
              <label>Introduction</label>
              <textarea
                className="form-control"
                rows="3"
                value={form.introduction}
                onChange={(event) => setForm({ ...form, introduction: event.target.value })}
              />
            </div>
            <div className="field">
              <label>Definition</label>
              <textarea
                className="form-control"
                rows="3"
                value={form.definition}
                onChange={(event) => setForm({ ...form, definition: event.target.value })}
              />
            </div>
          </div>

          <div className="form-two">
            <div className="field">
              <label>Why this topic matters</label>
              <textarea
                className="form-control"
                rows="3"
                value={form.importance}
                onChange={(event) => setForm({ ...form, importance: event.target.value })}
              />
            </div>
            <div className="field">
              <label>Detailed explanation</label>
              <textarea
                className="form-control"
                rows="7"
                value={form.content}
                onChange={(event) => setForm({ ...form, content: event.target.value })}
              />
            </div>
          </div>

          <div className="field">
            <label>Detailed explanation (Kinyarwanda)</label>
            <textarea
              className="form-control"
              rows="5"
              value={form.content_rw}
              onChange={(event) => setForm({ ...form, content_rw: event.target.value })}
            />
          </div>

          <div className="form-two">
            {lessonArrays.map((field) => (
              <div className="field" key={field}>
                <label>{lessonFieldLabels[field]} (JSON array)</label>
                <textarea
                  className="form-control code-input"
                  rows="5"
                  value={form[field]}
                  onChange={(event) => setForm({ ...form, [field]: event.target.value })}
                />
              </div>
            ))}
          </div>

          <div className="form-two">
            <div className="field">
              <label>Lesson challenge</label>
              <textarea
                className="form-control"
                rows="4"
                value={form.lesson_challenge}
                onChange={(event) => setForm({ ...form, lesson_challenge: event.target.value })}
              />
            </div>
            <div className="field">
              <label>Lesson summary</label>
              <textarea
                className="form-control"
                rows="4"
                value={form.lesson_summary}
                onChange={(event) => setForm({ ...form, lesson_summary: event.target.value })}
              />
            </div>
          </div>

          <div className="form-two">
            <div className="field">
              <label>Video URL (optional)</label>
              <input
                type="url"
                className="form-control"
                value={form.video_url}
                onChange={(event) => setForm({ ...form, video_url: event.target.value })}
              />
            </div>
            <div className="field">
              <label>Resource URL (optional)</label>
              <input
                type="url"
                className="form-control"
                value={form.resource_url}
                onChange={(event) => setForm({ ...form, resource_url: event.target.value })}
              />
            </div>
          </div>

          <label className="checkbox-line">
            <input
              type="checkbox"
              checked={form.published}
              onChange={(event) => setForm({ ...form, published: event.target.checked })}
            />{' '}
            Publish this lesson to students
          </label>

          <div className="modal-actions">
            {editing && (
              <button
                className="btn btn-outline"
                type="button"
                onClick={() => {
                  setEditing(null)
                  setForm({ ...blankLesson, section_id: sections[0]?.id || '' })
                }}
              >
                Cancel
              </button>
            )}
            <button className="btn btn-primary" disabled={busy}>
              {busy ? t('loading') : editing ? 'Save changes' : 'Add lesson'}
            </button>
          </div>
        </form>
      )}

      <div className="admin-table-wrap card">
        <table className="admin-table">
          <thead>
            <tr>
              <th>Position</th>
              <th>Lesson</th>
              <th>Length</th>
              <th>Status</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {rows.map((row, index) => (
              <tr key={row.id}>
                <td>{row.position}</td>
                <td>
                  <strong>{row.title}</strong>
                  <small>{row.content?.slice(0, 100)}</small>
                </td>
                <td>{row.duration_minutes} min</td>
                <td>
                  <button
                    className={`table-status ${row.published ? 'published' : 'draft'}`}
                    disabled={busy}
                    onClick={() => toggleLessonPublished(row)}
                  >
                    {row.published ? 'Published' : 'Draft'}
                  </button>
                </td>
                <td className="table-actions">
                  <button
                    className="icon-btn"
                    disabled={busy || index === 0}
                    onClick={() =>
                      reorder(rows, index, -1, 'reorder_course_lessons', 'p_lesson_ids')
                    }
                    title="Move lesson up"
                  >
                    <ChevronUp size={15} />
                  </button>
                  <button
                    className="icon-btn"
                    disabled={busy || index === rows.length - 1}
                    onClick={() =>
                      reorder(rows, index, 1, 'reorder_course_lessons', 'p_lesson_ids')
                    }
                    title="Move lesson down"
                  >
                    <ChevronDown size={15} />
                  </button>
                  <button
                    className="icon-btn"
                    onClick={() => editLesson(row)}
                    title="Edit lesson"
                  >
                    <Pencil size={15} />
                  </button>
                  <button
                    className="icon-btn danger"
                    onClick={() => removeLesson(row.id)}
                    title="Delete lesson"
                  >
                    <Trash2 size={15} />
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {!rows.length && <div className="empty-state">{t('noResults')}</div>}
      </div>
    </div>
  )
}
