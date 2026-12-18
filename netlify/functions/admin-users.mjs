import { createClient } from '@supabase/supabase-js'

const userIdPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      'Content-Type': 'application/json',
      'Cache-Control': 'no-store',
    },
  })
}

export default async function handler(request) {
  if (request.method !== 'POST') {
    return json({ error: 'Method not allowed.' }, 405)
  }

  // 1. Server configuration
  const supabaseUrl =
    process.env.SUPABASE_URL ||
    process.env.VITE_SUPABASE_URL

  const anonKey =
    process.env.SUPABASE_ANON_KEY ||
    process.env.VITE_SUPABASE_ANON_KEY

  const serviceRoleKey =
    process.env.SUPABASE_SERVICE_ROLE_KEY

  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return json({
      error: 'Secure account management is not configured on the server.',
    }, 503)
  }

  // 2. Verify authentication token
  const authorization =
    request.headers.get('authorization') || ''

  const token = authorization.startsWith('Bearer ')
    ? authorization.slice(7)
    : ''

  if (!token) {
    return json({ error: 'Sign in is required.' }, 401)
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
    global: {
      headers: {
        Authorization: `Bearer ${token}`,
      },
    },
  })

  let authData

  try {
    const { data, error } =
      await userClient.auth.getUser(token)

    if (error || !data.user) {
      return json({
        error: 'Your session is invalid or expired.',
      }, 401)
    }

    authData = data
  } catch {
    return json({
      error: 'Unable to verify your account.',
    }, 502)
  }

  // 3. Verify administrator role
  const { data: profile, error: profileError } =
    await userClient
      .from('profiles')
      .select('role')
      .eq('id', authData.user.id)
      .single()

  if (profileError) {
    return json({
      error: 'Unable to verify administrator access.',
    }, 502)
  }

  if (profile?.role !== 'admin') {
    return json({
      error: 'Administrator access is required.',
    }, 403)
  }

  // 4. Validate request body
  let body

  try {
    body = await request.json()
  } catch {
    return json({ error: 'Invalid request body.' }, 400)
  }

  const { user_id: userId, action } = body || {}

  if (
    typeof userId !== 'string' ||
    !userIdPattern.test(userId) ||
    !['suspend', 'reactivate'].includes(action)
  ) {
    return json({
      error: 'Provide a valid user ID and account action.',
    }, 400)
  }

  if (userId === authData.user.id) {
    return json({
      error: 'You cannot change your own account status.',
    }, 400)
  }

  // 5. Use server-only service role key
  const adminClient = createClient(
    supabaseUrl,
    serviceRoleKey,
    {
      auth: {
        autoRefreshToken: false,
        persistSession: false,
      },
    }
  )

  // 6. Verify target account
  const { data: target, error: targetError } =
    await adminClient
      .from('profiles')
      .select('role')
      .eq('id', userId)
      .maybeSingle()

  if (targetError) {
    return json({
      error: 'Unable to verify the target account.',
    }, 502)
  }

  if (!target) {
    return json({
      error: 'User profile not found.',
    }, 404)
  }

  if (target.role !== 'student') {
    return json({
      error: 'Only student accounts can be suspended through this action.',
    }, 403)
  }

  // 7. Suspend or reactivate account
  const { error: updateError } =
    await adminClient.auth.admin.updateUserById(userId, {
      ban_duration:
        action === 'suspend' ? '720h' : 'none',
    })

  if (updateError) {
    return json({
      error: updateError.message,
    }, 502)
  }

  return json({
    success: true,
    account_status:
      action === 'suspend' ? 'suspended' : 'active',
  })
}

export const config = {
  path: '/api/admin-users',
  method: ['POST'],
}
