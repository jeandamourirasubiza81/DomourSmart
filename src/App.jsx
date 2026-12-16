
import { lazy, Suspense } from 'react'
import { BrowserRouter, Outlet, Route, Routes, Link } from 'react-router-dom'
import { Toaster } from 'react-hot-toast'

import Navbar from './components/Navbar'
import Footer from './components/Footer'
import ProtectedRoute from './components/ProtectedRoute'

// Public pages
const Home = lazy(() => import('./pages/Home'))
const Courses = lazy(() => import('./pages/Courses'))
const CourseDetails = lazy(() => import('./pages/CourseDetails'))
const LoginModule = lazy(() => import('./pages/Login'))
const ResetPassword = lazy(() =>
  import('./pages/Login').then((module) => ({
    default: module.ResetPassword,
  }))
)
const Register = lazy(() => import('./pages/Register'))
const VerifyCertificate = lazy(() => import('./pages/VerifyCertificate'))

// Student pages
const Dashboard = lazy(() => import('./pages/Dashboard'))
const Lesson = lazy(() => import('./pages/Lesson'))
const Quiz = lazy(() => import('./pages/Quiz'))
const MyCertificates = lazy(() => import('./pages/MyCertificates'))
const Profile = lazy(() => import('./pages/Profile'))

// Admin pages
const AdminLayout = lazy(() => import('./admin/AdminLayout'))
const AdminDashboard = lazy(() => import('./admin/AdminDashboard'))
const ManageCourses = lazy(() => import('./admin/ManageCourses'))
const ManageLessons = lazy(() => import('./admin/ManageLessons'))
const ManageStudents = lazy(() => import('./admin/ManageStudents'))
const ManageQuizzes = lazy(() => import('./admin/ManageQuizzes'))
const ExamResults = lazy(() => import('./admin/ExamResults'))
const CertificateRequests = lazy(() => import('./admin/CertificateRequests'))
const ManageUsers = lazy(() => import('./admin/ManageUsers'))
const UserActivity = lazy(() => import('./admin/UserActivity'))
const IssuedCertificates = lazy(() => import('./admin/IssuedCertificates'))
const AdminSettings = lazy(() => import('./admin/AdminSettings'))

// Public website layout
function SiteLayout() {
  return (
    <>
      <Navbar />
      <Outlet />
      <Footer />
    </>
  )
}

// 404 page
function NotFound() {
  return (
    <main className="page-main not-found">
      <div>
        <span className="eyebrow">404 · PAGE NOT FOUND</span>
        <h1>That path isn’t on this learning journey.</h1>
        <p>We couldn’t find the page you were looking for.</p>
        <Link className="btn btn-primary" to="/">
          Return home
        </Link>
      </div>
    </main>
  )
}

export default function App() {
  return (
    <BrowserRouter>
      <Toaster
        position="top-right"
        toastOptions={{
          duration: 4000,
          style: {
            borderRadius: '12px',
            fontFamily: 'DM Sans, sans-serif',
            fontSize: '14px',
          },
        }}
      />

      <Suspense fallback={<div className="route-loading">Loading…</div>}>
        <Routes>

          {/* PUBLIC AND STUDENT WEBSITE */}
          <Route element={<SiteLayout />}>
            <Route path="/" element={<Home />} />
            <Route path="/courses" element={<Courses />} />
            <Route path="/courses/:id" element={<CourseDetails />} />
            <Route path="/verify-certificate" element={<VerifyCertificate />} />

            <Route path="/login" element={<LoginModule />} />
            <Route path="/register" element={<Register />} />
            <Route path="/reset-password" element={<ResetPassword />} />

            {/* Protected student routes */}
            <Route element={<ProtectedRoute />}>
              <Route path="/dashboard" element={<Dashboard />} />
              <Route path="/profile" element={<Profile />} />
              <Route path="/certificates" element={<MyCertificates />} />

              <Route
                path="/courses/:courseId/lessons/:lessonId"
                element={<Lesson />}
              />

              <Route
                path="/courses/:courseId/quiz"
                element={<Quiz />}
              />

              <Route
                path="/courses/:courseId/quiz/:quizId"
                element={<Quiz />}
              />
            </Route>
          </Route>

          {/* INDEPENDENT ADMIN DASHBOARD */}
          <Route element={<ProtectedRoute admin />}>
            <Route path="/admin" element={<AdminLayout />}>
              <Route index element={<AdminDashboard />} />
              <Route path="users" element={<ManageUsers />} />
              <Route path="activity" element={<UserActivity />} />
              <Route path="courses" element={<ManageCourses />} />
              <Route path="lessons" element={<ManageLessons />} />
              <Route path="students" element={<ManageStudents />} />
              <Route path="quizzes" element={<ManageQuizzes />} />
              <Route path="results" element={<ExamResults />} />

              <Route
                path="certificate-requests"
                element={<CertificateRequests />}
              />

              <Route
                path="certificates"
                element={<IssuedCertificates />}
              />

              <Route path="settings" element={<AdminSettings />} />
            </Route>
          </Route>

          {/* NOT FOUND */}
          <Route path="*" element={<NotFound />} />

        </Routes>
      </Suspense>
    </BrowserRouter>
  )
}
