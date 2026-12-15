import { Search, SlidersHorizontal } from 'lucide-react'
import { useEffect, useMemo, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import CourseCard from '../components/CourseCard'
import { useLanguage } from '../context/LanguageContext'
import { categories } from '../data/courseCategories'
import { getCourses } from '../services/courseService'
import { filterCourses, normalizeCourseValue } from '../utils/courseFilters'
import toast from 'react-hot-toast'

const categoryTranslationKeys = {
  Programming: 'categoryProgramming',
  'Web Development': 'categoryWeb',
  'AI & Technology': 'categoryAi',
  Business: 'categoryBusiness',
  'Digital Marketing': 'categoryMarketing',
  English: 'categoryEnglish',
  'Computer Basics': 'categoryComputer',
}

export default function Courses() {
  const { t, language } = useLanguage()
  const [params, setParams] = useSearchParams()
  const [courses, setCourses] = useState([])
  const [source, setSource] = useState('loading')
  const [search, setSearch] = useState('')
  const [loading, setLoading] = useState(true)
  const [loadError, setLoadError] = useState('')
  const requestedCategory = params.get('category') || ''
  const category = categories.find((item) => normalizeCourseValue(item) === normalizeCourseValue(requestedCategory)) || requestedCategory
  useEffect(() => {
    let active = true
    setLoading(true)
    setLoadError('')
    getCourses(language)
      .then(({ courses: rows, source: origin }) => {
        if (active) {
          setCourses(rows)
          setSource(origin)
        }
      })
      .catch((error) => {
        if (active) {
          setSource('error')
          setLoadError(error.message || t('error'))
          toast.error(error.message || t('error'))
        }
      })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [language, t])
  const visible = useMemo(() => filterCourses(courses, { category, search }), [courses, category, search])
  return <main className="page-main"><div className="container">
    <div className="catalog-heading"><span className="eyebrow"><SlidersHorizontal size={14} /> {t('learningPaths')}</span><h1 className="page-title">{t('navCourses')}</h1><p className="page-subtitle">{t('courseCatalogIntro')}</p></div>
    {source === 'unconfigured' && <div className="notice-banner"><span className="notice-dot" />{t('setupRequired')}</div>}
    <div className="catalog-controls"><label className="search-field"><Search size={18} /><input value={search} onChange={(event) => setSearch(event.target.value)} placeholder={t('searchPlaceholder')} /></label><select className="form-control category-filter" value={category} onChange={(event) => setParams(event.target.value ? { category: event.target.value } : {})}><option value="">{t('allCategories')}</option>{categories.map((item) => <option key={item} value={item}>{t(categoryTranslationKeys[item])}</option>)}</select></div>
    {loading ? <div className="loading-grid">{[1, 2, 3].map((item) => <div className="skeleton-card" key={item} />)}</div> : loadError ? <div className="card empty-state">{t('courseLoadError')} {loadError}</div> : visible.length ? <div className="course-grid">{visible.map((course) => <CourseCard key={course.id} course={course} />)}</div> : <div className="card empty-state">{source === 'unconfigured' ? t('setupRequired') : t('noCourses')}</div>}
  </div></main>
}
