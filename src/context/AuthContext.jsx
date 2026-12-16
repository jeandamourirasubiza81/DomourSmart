import { createContext, useContext, useEffect, useMemo, useState } from 'react'
import { supabase, supabaseConfigured } from '../services/supabase'

const AuthContext = createContext(null)

export function AuthProvider({ children }) {
  const [session, setSession] = useState(null)
  const [profile, setProfile] = useState(null)
  const [loading, setLoading] = useState(supabaseConfigured)

  useEffect(() => {
    if (!supabase) return
    let active = true
    let revision = 0
    let authEventObserved = false
    const synchronize = async (nextSession) => {
      const currentRevision = ++revision
      setLoading(true)
      setSession(nextSession)
      if (!nextSession) {
        setProfile(null)
        if (active && currentRevision === revision) setLoading(false)
        return
      }
      try {
        const { data, error } = await supabase.from('profiles').select('id, full_name, role, avatar_url').eq('id', nextSession.user.id).single()
        if (error) console.error('Unable to load account profile:', error.message)
        if (!active || currentRevision !== revision) return
        setProfile(error ? null : data)
        setLoading(false)
      } catch (error) {
        console.error('Unable to load account profile:', error)
        if (!active || currentRevision !== revision) return
        setProfile(null)
        setLoading(false)
      }
    }
    const { data: listener } = supabase.auth.onAuthStateChange((_event, nextSession) => {
      authEventObserved = true
      setSession(nextSession)
      setLoading(true)
      if (!nextSession) setProfile(null)
      queueMicrotask(() => { if (active) void synchronize(nextSession) })
    })
    supabase.auth.getSession().then(({ data, error }) => {
      if (error) console.error('Unable to restore session:', error.message)
      if (active && !authEventObserved) void synchronize(data.session)
    }).catch((error) => {
      console.error('Unable to restore session:', error)
      if (active && !authEventObserved) void synchronize(null)
    })
    return () => { active = false; revision += 1; listener.subscription.unsubscribe() }
  }, [])

  const value = useMemo(() => ({ session, user: session?.user || null, profile, loading, configured: supabaseConfigured }), [session, profile, loading])
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth() {
  const value = useContext(AuthContext)
  if (!value) throw new Error('useAuth must be used within AuthProvider')
  return value
}
