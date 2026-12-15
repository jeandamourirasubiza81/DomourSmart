import { Navigate, Outlet, useLocation } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'
import { useLanguage } from '../context/LanguageContext'

export default function ProtectedRoute({ admin = false }) {
  const { user, profile, loading, configured } = useAuth()
  const { t } = useLanguage()
  const location = useLocation()
  if (loading) return <div className="route-loading">{t('loading')}</div>
  if (!configured) return <Navigate to="/login" state={{ from: location }} replace />
  if (!user) return <Navigate to="/login" state={{ from: location }} replace />
  if (admin && profile?.role !== 'admin') return <Navigate to="/dashboard" replace />
  return <Outlet />
}
