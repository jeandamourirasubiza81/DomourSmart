import { Globe, UserRound } from 'lucide-react'
import { Link } from 'react-router-dom'
import { useLanguage } from '../context/LanguageContext'

export default function AdminSettings() {
  const { t, language } = useLanguage()

  return <div className="admin-page">
    <div className="admin-page-heading"><div><span className="eyebrow">{t('admin')}</span><h1 className="page-title">{t('settings')}</h1><p className="page-subtitle">{t('adminSettingsSummary')}</p></div></div>
    <section className="admin-settings-card card">
      <div><UserRound size={19} /><span><strong>{t('profile')}</strong><small>{t('adminProfileSettings')}</small></span><Link className="btn btn-outline btn-small" to="/profile">{t('openProfile')}</Link></div>
      <div><Globe size={19} /><span><strong>{t('language')}</strong><small>{language === 'rw' ? 'Kinyarwanda' : 'English'} · {t('languageSettingsNotice')}</small></span></div>
    </section>
  </div>
}
