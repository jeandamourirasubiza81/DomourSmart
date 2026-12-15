import { Bot, Send, Sparkles } from 'lucide-react'
import { useState } from 'react'
import { useLanguage } from '../context/LanguageContext'
import { supabaseConfigured } from '../services/supabase'
import { useAuth } from '../context/AuthContext'

export default function AiTutor({ course, lesson }) {
  const { t, language } = useLanguage()
  const { session } = useAuth()
  const [question, setQuestion] = useState('')
  const [answer, setAnswer] = useState('')
  const [busy, setBusy] = useState(false)
  const [configured, setConfigured] = useState(null)
  const ask = async (event) => {
    event.preventDefault()
    if (!question.trim() || busy) return
    setBusy(true); setAnswer('')
    try {
      const response = await fetch('/api/tutor', {
        method: 'POST', headers: { 'Content-Type': 'application/json', ...(session?.access_token ? { Authorization: `Bearer ${session.access_token}` } : {}) },
        body: JSON.stringify({ question: question.trim(), language, lessonTitle: lesson?.title, courseTitle: course?.title }),
      })
      if (!response.headers.get('content-type')?.includes('application/json')) { setConfigured(false); return }
      const data = await response.json()
      if (response.status === 503 && data.code === 'AI_NOT_CONFIGURED') { setConfigured(false); return }
      if (!response.ok) throw new Error(data.error || t('error'))
      setConfigured(true); setAnswer(data.answer)
    } catch (error) { setAnswer(error.message || t('error')) } finally { setBusy(false) }
  }
  return <section className="ai-tutor card"><div className="ai-tutor-head"><span className="ai-tutor-icon"><Bot size={19} /></span><div><h2>{t('askTutor')}</h2><p>Get help with the concepts in this lesson.</p></div><Sparkles className="ai-spark" size={17} /></div>
    {(!supabaseConfigured || !session) && <div className="ai-setup-note">{t('setupRequired')}</div>}
    {configured === false && <div className="ai-setup-note">{t('tutorSetup')}</div>}
    {answer && <div className="ai-answer"><strong>Smart Academy Tutor</strong><p>{answer}</p></div>}
    <form className="ai-tutor-form" onSubmit={ask}><input className="form-control" value={question} onChange={(event) => setQuestion(event.target.value)} placeholder={t('yourQuestion')} disabled={busy || !session} /><button className="btn btn-primary btn-small" disabled={busy || !question.trim() || !session}>{busy ? t('loading') : <>{t('send')} <Send size={14} /></>}</button></form>
  </section>
}
