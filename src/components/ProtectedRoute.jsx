import { Navigate, Outlet, useLocation } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'

export default function ProtectedRoute({ admin = false }) {
  const { user, profile, loading, configured } = useAuth()
  const { t } = useLanguage()
  const location = useLocation()

  if (!configured) {
    return <Navigate to="/login" state={{ from: location }} replace />
  }

  // Tegereza ko session/auth irangiza gupakirwa mbere yo gusuzuma
  if (loading) {
    return <div className="route-loading">{t('loading')}</div>
  }

  // Niba atinjiye (cyangwa nta user session ihari), wohereze kuri login
  if (!user) {
    return <Navigate to="/login" state={{ from: location }} replace />
  }

  // Niba paji isaba uburenganzira bwa Admin
  if (admin) {
    const normalizedRole = profile?.role?.toString().trim().toLowerCase()
    const isValidAdmin =
      normalizedRole === 'admin' &&
      (!profile?.id || profile.id === user.id)

    if (!isValidAdmin) {
      return <Navigate to="/dashboard" replace />
    }
  }

  return <Outlet />
}
