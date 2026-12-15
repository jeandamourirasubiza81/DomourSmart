import { ArrowUpRight, BookOpen } from 'lucide-react'
import { Link } from 'react-router-dom'
import { useLanguage } from '../context/LanguageContext'

export default function Footer() {
  const { t } = useLanguage()
  return <footer className="site-footer"><div className="container footer-main">
    <div className="footer-brand"><Link className="brand" to="/"><span className="brand-mark"><BookOpen size={19} /></span><span>smart<span>academy</span></span></Link><p>{t('footerText')}</p></div>
    <div><h4>{t('browse')}</h4><Link to="/courses">{t('navCourses')}</Link><Link to="/#categories">{t('categories')}</Link></div>
    <div><h4>{t('account')}</h4><Link to="/dashboard">{t('navDashboard')}</Link><Link to="/login">{t('navLogin')}</Link></div>
    <div className="footer-cta"><span>{t('trusted')}</span><Link to="/courses">{t('exploreCourses')} <ArrowUpRight size={15} /></Link></div>
  </div><div className="container footer-bottom"><span>© {new Date().getFullYear()} Smart Academy</span><span>Learn with purpose. Build your future.</span></div></footer>
}
