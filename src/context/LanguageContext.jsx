import { createContext, useContext, useMemo, useState } from 'react'
import { translations } from '../data/translations'

const LanguageContext = createContext(null)

export function LanguageProvider({ children }) {
  const [language, setLanguage] = useState(() => localStorage.getItem('smart-academy-language') || 'en')
  const changeLanguage = (next) => {
    localStorage.setItem('smart-academy-language', next)
    setLanguage(next)
  }
  const value = useMemo(() => ({ language, setLanguage: changeLanguage, t: (key) => translations[language]?.[key] || translations.en[key] || key }), [language])
  return <LanguageContext.Provider value={value}>{children}</LanguageContext.Provider>
}

export function useLanguage() {
  const value = useContext(LanguageContext)
  if (!value) throw new Error('useLanguage must be used within LanguageProvider')
  return value
}
