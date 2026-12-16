import { useEffect, useState } from 'react'
import toast from 'react-hot-toast'
import { Plus, Pencil, Trash2, X } from 'lucide-react'
import { categories } from '../data/courseCategories'
import { requireSupabase } from '../services/supabase'
import { useLanguage } from '../context/LanguageContext'

const blank = {
  title: '',
  category: categories[0],
  description: '',
  instructor: '',
  difficulty: 'Beginner',
  duration: '',
  thumbnail_url: '',
  published: false,
}

export default function ManageCourses() {
  const { t } = useLanguage()
  const [rows, setRows] = useState([])
  const [form, setForm] = useState(blank)
  const [editing, setEditing] = useState(null)
  const [open, setOpen] = useState(false)
  const [busy, setBusy] = useState(false)
  const [togglingId, setTogglingId] = useState('')
  const [thumbnailFile, setThumbnailFile] = useState(null)

  const load = async () => {
    const { data, error } = await requireSupabase()
      .from('courses')
      .select(
        'id,title,category,description,instructor,difficulty,duration,thumbnail_url,published,created_at'
      )
      .order('created_at', { ascending: false })
    if (error) throw error
    setRows(data || [])
  }

  useEffect(() => {
    load().catch((error) => toast.error(error.message || t('error')))
  }, [])

  const save = async (event) => {
    event.preventDefault()
    setBusy(true)
    try {
      let thumbnailUrl = form.thumbnail_url.trim()
      if (thumbnailFile) {
        const safeName = thumbnailFile.name.replace(/[^a-zA-Z0-9._-]/g, '-')
        const path = `course-thumbnails/${crypto.randomUUID()}-${safeName}`
        const { error: uploadError } = await requireSupabase()
          .storage.from('academy-assets')
          .upload(path, thumbnailFile, {
            contentType: thumbnailFile.type,
            cacheControl: '3600',
          })
        if (uploadError) throw uploadError
        thumbnailUrl = requireSupabase()
          .storage.from('academy-assets')
          .getPublicUrl(path).data.publicUrl
      }
      const payload = {
        ...form,
        thumbnail_url: thumbnailUrl || null,
        title: form.title.trim(),
        description: form.description.trim(),
      }
      const request = editing
        ? requireSupabase().from('courses').update(payload).eq('id', editing)
        : requireSupabase().from('courses').insert(payload)
      const { error } = await request
      if (error) throw error
      await load()
      setOpen(false)
      setEditing(null)
      setForm(blank)
      setThumbnailFile(null)
      toast.success('Course saved.')
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setBusy(false)
    }
  }

  const togglePublished = async (row) => {
    setTogglingId(row.id)
    try {
      const nextStatus = !row.published
      const { error } = await requireSupabase()
        .from('courses')
        .update({ published: nextStatus })
        .eq('id', row.id)
      if (error) throw error
      setRows((prev) =>
        prev.map((item) =>
          item.id === row.id ? { ...item, published: nextStatus } : item
        )
      )
      toast.success(
        nextStatus ? 'Course published.' : 'Course moved to Draft.'
      )
    } catch (error) {
      toast.error(error.message || t('error'))
    } finally {
      setTogglingId('')
    }
  }

  const edit = (row) => {
    setEditing(row.id)
    setThumbnailFile(null)
    setForm({
      title: row.title,
      category: row.category,
      description: row.description,
      instructor: row.instructor || '',
      difficulty: row.difficulty || 'Beginner',
      duration: row.duration || '',
      thumbnail_url: row.thumbnail_url || '',
      published: row.published,
    })
    setOpen(true)
  }

  const remove = async (id) => {
    if (
      !window.confirm(
        'Delete this course and its course content? This is irreversible. Courses with enrollments or learning history are protected.'
      )
    ) {
      return
    }
    try {
      const { error } = await requireSupabase().rpc('admin_delete_course', {
        p_course_id: id,
      })
      if (error) throw error
      await load()
      toast.success('Course deleted.')
    } catch (error) {
      toast.error(error.message || t('error'))
    }
  }

  return (
    <div className="admin-page">
      <div className="admin-page-heading">
        <div>
          <span className="eyebrow">{t('admin')}</span>
          <h1 className="page-title">{t('manageCourses')}</h1>
          <p className="page-subtitle">
            Create and maintain the published course catalog.
          </p>
        </div>
        <button
          className="btn btn-primary"
          onClick={() => {
            setEditing(null)
            setForm(blank)
            setThumbnailFile(null)
            setOpen(true)
          }}
        >
          <Plus size={16} /> Add course
        </button>
      </div>

      <div className="admin-table-wrap card">
        <table className="admin-table">
          <thead>
            <tr>
              <th>Course</th>
              <th>Category</th>
              <th>Instructor</th>
              <th>Level</th>
              <th>Status</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {rows.map((row) => (
              <tr key={row.id}>
                <td>
                  <strong>{row.title}</strong>
                  <small>{row.duration || 'Self-paced'}</small>
                </td>
                <td>{row.category}</td>
                <td>{row.instructor}</td>
                <td>{row.difficulty}</td>
                <td>
                  <button
                    type="button"
                    disabled={togglingId === row.id}
                    onClick={() => togglePublished(row)}
                    title="Click to toggle Published / Draft"
                    style={{ background: 'none', border: 'none', padding: 0, cursor: 'pointer' }}
                  >
                    <span
                      className={`table-status ${
                        row.published ? 'published' : 'draft'
                      }`}
                    >
                      {togglingId === row.id
                        ? '...'
                        : row.published
                        ? 'Published'
                        : 'Draft'}
                    </span>
                  </button>
                </td>
                <td className="table-actions">
                  <button
                    className="icon-btn"
                    onClick={() => edit(row)}
                    title="Edit"
                  >
                    <Pencil size={15} />
                  </button>
                  <button
                    className="icon-btn danger"
                    onClick={() => remove(row.id)}
                    title="Delete"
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

      {open && (
        <div
          className="modal-backdrop"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) setOpen(false)
          }}
        >
          <form className="admin-modal card" onSubmit={save}>
            <div className="modal-heading">
              <h2>{editing ? 'Edit course' : 'Create course'}</h2>
              <button
                className="icon-btn"
                type="button"
                onClick={() => setOpen(false)}
              >
                <X size={18} />
              </button>
            </div>
            <div className="field">
              <label>Course title</label>
              <input
                className="form-control"
                required
                value={form.title}
                onChange={(e) => setForm({ ...form, title: e.target.value })}
              />
            </div>
            <div className="form-two">
              <div className="field">
                <label>Category</label>
                <select
                  className="form-control"
                  value={form.category}
                  onChange={(e) =>
                    setForm({ ...form, category: e.target.value })
                  }
                >
                  {categories.map((category) => (
                    <option key={category}>{category}</option>
                  ))}
                </select>
              </div>
              <div className="field">
                <label>Difficulty</label>
                <select
                  className="form-control"
                  value={form.difficulty}
                  onChange={(e) =>
                    setForm({ ...form, difficulty: e.target.value })
                  }
                >
                  {['Beginner', 'Intermediate', 'Advanced'].map((level) => (
                    <option key={level}>{level}</option>
                  ))}
                </select>
              </div>
            </div>
            <div className="form-two">
              <div className="field">
                <label>Instructor</label>
                <input
                  className="form-control"
                  value={form.instructor}
                  onChange={(e) =>
                    setForm({ ...form, instructor: e.target.value })
                  }
                />
              </div>
              <div className="field">
                <label>Duration</label>
                <input
                  className="form-control"
                  value={form.duration}
                  onChange={(e) =>
                    setForm({ ...form, duration: e.target.value })
                  }
                  placeholder="e.g. 4 weeks"
                />
              </div>
            </div>
            <div className="field">
              <label>Description</label>
              <textarea
                className="form-control"
                rows="3"
                required
                value={form.description}
                onChange={(e) =>
                  setForm({ ...form, description: e.target.value })
                }
              />
            </div>
            <div className="field">
              <label>Thumbnail image URL</label>
              <input
                className="form-control"
                type="url"
                value={form.thumbnail_url}
                onChange={(e) => {
                  setForm({ ...form, thumbnail_url: e.target.value })
                  setThumbnailFile(null)
                }}
                placeholder="https://..."
              />
            </div>
            <div className="field">
              <label>Or upload a thumbnail</label>
              <input
                className="form-control"
                type="file"
                accept="image/jpeg,image/png,image/webp"
                onChange={(e) => {
                  const file = e.target.files?.[0]
                  if (file && file.size > 5 * 1024 * 1024) {
                    toast.error('Thumbnail must be smaller than 5 MB.')
                    e.target.value = ''
                    return
                  }
                  setThumbnailFile(file || null)
                }}
              />
              <small className="muted">JPG, PNG, or WebP. Maximum 5 MB.</small>
            </div>
            <label className="checkbox-line">
              <input
                type="checkbox"
                checked={form.published}
                onChange={(e) =>
                  setForm({ ...form, published: e.target.checked })
                }
              />{' '}
              Publish this course in the catalog
            </label>
            <div className="modal-actions">
              <button
                className="btn btn-outline"
                type="button"
                onClick={() => {
                  setOpen(false)
                  setThumbnailFile(null)
                }}
              >
                Cancel
              </button>
              <button className="btn btn-primary" disabled={busy}>
                {busy ? t('loading') : 'Save course'}
              </button>
            </div>
          </form>
        </div>
      )}
    </div>
  )
}
