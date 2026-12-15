import { ArrowRight, ArrowUpRight, BadgeCheck, BookOpen, BrainCircuit, BriefcaseBusiness, Code2, Laptop, Languages, Megaphone, Sparkles, Target, UsersRound } from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import toast from 'react-hot-toast'
import CourseCard from '../components/CourseCard'
import { useLanguage } from '../context/LanguageContext'
import { categories } from '../data/courseCategories'
import { getCourses } from '../services/courseService'

const categoryIcons = [Code2, Laptop, BrainCircuit, BriefcaseBusiness, Megaphone, Languages, Laptop]
const categoryTranslationKeys = {
  Programming: 'categoryProgramming',
  'Web Development': 'categoryWeb',
  'AI & Technology': 'categoryAi',
  Business: 'categoryBusiness',
  'Digital Marketing': 'categoryMarketing',
  English: 'categoryEnglish',
  'Computer Basics': 'categoryComputer',
}

export default function Home() {
  const { t, language } = useLanguage()
  const [courses, setCourses] = useState([])
  const [source, setSource] = useState('loading')

  useEffect(() => {
    let active = true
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
          toast.error(error.message || t('error'))
        }
      })
    return () => { active = false }
  }, [language, t])

  return <main>
    <section className="hero"><div className="container hero-grid">
      <div className="hero-copy"><span className="eyebrow"><span className="eyebrow-dot" />{t('heroEyebrow')}</span><h1>{t('heroTitle')}</h1><p>{t('heroBody')}</p><div className="hero-actions"><Link className="btn btn-primary" to="/courses">{t('exploreCourses')} <ArrowRight size={17} /></Link><Link className="hero-secondary" to="/register">{t('startLearning')} <ArrowUpRight size={16} /></Link></div>
        <div className="hero-proof"><div className="avatar-stack"><BookOpen size={19} /></div><div><strong>{source === 'loading' ? '…' : courses.length} {t('heroStatCourses')}</strong><small>{source === 'live' ? t('liveCourseNote') : source === 'unconfigured' ? t('setupRequired') : t('courseCatalogIntro')}</small></div></div>
      </div>
      <div className="hero-visual"><div className="hero-orb orb-bg" /><div className="hero-panel card"><div className="hero-panel-top"><span className="panel-dot" /><span className="panel-dot" /><span className="panel-dot" /><span className="panel-caption">YOUR LEARNING SPACE</span></div><div className="hero-lesson-icon"><Code2 size={26} /></div><span className="hero-panel-tag">WEB DEVELOPMENT</span><h3>Make ideas<br />work on the web.</h3><div className="hero-lines"><i /><i /><i /></div><div className="hero-panel-bottom"><div className="mini-avatars"><span>A</span><span>K</span><span>E</span></div><span>Learn together, grow together</span></div></div><div className="floating-stat card"><span className="float-icon"><Target size={17} /></span><div><strong>One lesson at a time</strong><small>Progress you can feel</small></div><BadgeCheck className="float-check" size={18} /></div><div className="floating-note card"><Sparkles size={16} /><span>Build a skill. Build your future.</span></div></div>
    </div><div className="container hero-stats"><div><strong>{source === 'loading' ? '…' : courses.length}</strong><span>{t('heroStatCourses')}</span></div><i /><div><strong>100%</strong><span>{t('heroStatFlexible')}</span></div><i /><div><strong>—</strong><span>{t('heroStatStudents')}</span></div></div></section>
    <section className="section category-section" id="categories"><div className="container"><div className="section-heading"><div><span className="eyebrow">{t('trusted')}</span><h2>{t('categories')}</h2><p>Choose a path that fits where you want to go.</p></div><Link className="text-link" to="/courses">{t('viewAll')} <ArrowRight size={15} /></Link></div>
      <div className="category-grid">{categories.map((category, index) => { const Icon = categoryIcons[index]; return <Link key={category} to={`/courses?category=${encodeURIComponent(category)}`} className={`category-tile cat-${index}`}><span className="category-icon"><Icon size={20} /></span><strong>{t(categoryTranslationKeys[category])}</strong><span>{t('exploreCourses')} <ArrowUpRight size={14} /></span></Link> })}</div>
    </div></section>
    <section className="section popular-section"><div className="container"><div className="section-heading"><div><span className="eyebrow"><Sparkles size={14} /> HAND-PICKED FOR YOU</span><h2>{t('popular')}</h2><p>Practical learning, designed around real-world skills.</p></div><Link className="btn btn-outline" to="/courses">{t('viewAll')} <ArrowRight size={16} /></Link></div>
      {source === 'loading' ? <div className="loading-grid">{[1, 2, 3].map((item) => <div className="skeleton-card" key={item} />)}</div> : courses.length ? <div className="course-grid">{courses.slice(0, 3).map((course) => <CourseCard key={course.id} course={course} />)}</div> : <div className="card empty-state">{source === 'unconfigured' ? t('setupRequired') : source === 'error' ? t('error') : t('noLiveCourses')}</div>}
    </div></section>
    <section className="learning-cta"><div className="container cta-inner"><div><span className="eyebrow">YOUR NEXT CHAPTER</span><h2>Small steps today.<br />A bigger future tomorrow.</h2><p>Start with one skill. Find your rhythm. Keep moving forward.</p></div><div className="cta-right"><div className="cta-pills"><span><BookOpen size={15} /> Flexible learning</span><span><UsersRound size={15} /> Community-minded</span></div><Link className="btn btn-primary" to="/register">{t('startLearning')} <ArrowRight size={16} /></Link></div></div></section>
  </main>
}
