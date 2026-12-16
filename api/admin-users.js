import { createClient } from '@supabase/supabase-js'

const userIdPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i

export default async function handler(request, response) {
  if (request.method !== 'POST') {
    response.setHeader('Allow', 'POST')
    return response.status(405).json({ error: 'Method not allowed' })
  }

  const supabaseUrl = process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL
  const anonKey = process.env.SUPABASE_ANON_KEY || process.env.VITE_SUPABASE_ANON_KEY
  const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return response.status(503).json({ error: 'Secure account management is not configured on the server.' })
  }

  const authorization = request.headers.authorization || ''
  const token = authorization.startsWith('Bearer ') ? authorization.slice(7) : ''
  if (!token) return response.status(401).json({ error: 'Sign in is required.' })

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  })
  let authData
  let authError
  try {
    ({ data: authData, error: authError } = await userClient.auth.getUser(token))
  } catch {
    return response.status(502).json({ error: 'Unable to verify your account right now.' })
  }
  if (authError || !authData.user) {
    return response.status(401).json({ error: 'Your session is invalid or expired.' })
  }

  const { data: profile, error: profileError } = await userClient
    .from('profiles')
    .select('role')
    .eq('id', authData.user.id)
    .single()
  if (profileError) return response.status(502).json({ error: 'Unable to verify administrator access.' })
  if (profile?.role !== 'admin') {
    return response.status(403).json({ error: 'Administrator access is required.' })
  }

  const { user_id: userId, action } = request.body || {}
  if (typeof userId !== 'string' || !userIdPattern.test(userId) || !['suspend', 'reactivate'].includes(action)) {
    return response.status(400).json({ error: 'Provide a valid user ID and account action.' })
  }
  if (userId === authData.user.id) {
    return response.status(400).json({ error: 'You cannot suspend or reactivate your own account.' })
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  })
  const { data: target, error: targetError } = await adminClient
    .from('profiles')
    .select('role')
    .eq('id', userId)
    .maybeSingle()
  if (targetError) return response.status(502).json({ error: 'Unable to verify the target account.' })
  if (!target) return response.status(404).json({ error: 'User profile not found.' })
  if (target.role !== 'student') {
    return response.status(403).json({ error: 'Only student accounts can be suspended through this action.' })
  }

  const { error: updateError } = await adminClient.auth.admin.updateUserById(userId, {
    ban_duration: action === 'suspend' ? '720h' : 'none',
  })
  if (updateError) return response.status(502).json({ error: updateError.message })

  return response.status(200).json({ success: true, account_status: action === 'suspend' ? 'suspended' : 'active' })
}
