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
    const loadProfile = async (user) => {
      if (!user) { if (active) setProfile(null); return }
      const { data, error } = await supabase.from('profiles').select('id, full_name, role, avatar_url').eq('id', user.id).single()
      if (error) console.error('Unable to load account profile:', error.message)
      if (active) setProfile(data || { id: user.id, full_name: user.user_metadata?.full_name || '', role: 'student' })
    }
    supabase.auth.getSession().then(async ({ data, error }) => {
      if (error) console.error('Unable to restore session:', error.message)
      if (!active) return
      setSession(data.session)
      await loadProfile(data.session?.user)
      if (active) setLoading(false)
    })
    const { data: listener } = supabase.auth.onAuthStateChange((_event, nextSession) => {
      setSession(nextSession)
      if (!nextSession) setProfile(null)
      else queueMicrotask(() => loadProfile(nextSession.user))
      setLoading(false)
    })
    return () => { active = false; listener.subscription.unsubscribe() }
  }, [])

  const value = useMemo(() => ({ session, user: session?.user || null, profile, loading, configured: supabaseConfigured }), [session, profile, loading])
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth() {
  const value = useContext(AuthContext)
  if (!value) throw new Error('useAuth must be used within AuthProvider')
  return value
}
