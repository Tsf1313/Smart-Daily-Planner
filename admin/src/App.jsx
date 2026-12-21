import { AcceptHandover } from './components/Handover.jsx'
import { useEffect, useState } from 'react'
import { initializeApp } from '@firebase/app'
import { initializeAuth, inMemoryPersistence, signInWithEmailAndPassword, signOut } from '@firebase/auth'
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { openPortal } from './services/planner.js'
import AdminLayout from './layouts/AdminLayout.jsx'
import ActionHistoryPage from './pages/ActionHistoryPage.jsx'
import FacilityManagementPage from './pages/FacilityManagementPage.jsx'
import LoginPage from './pages/LoginPage.jsx'
import OverviewPage from './pages/OverviewPage.jsx'
import UserManagementPage from './pages/UserManagementPage.jsx'

const config = {
  apiKey: import.meta.env.VITE_FIREBASE_API_KEY,
  projectId: import.meta.env.VITE_FIREBASE_PROJECT_ID,
  appId: import.meta.env.VITE_FIREBASE_APP_ID,
}
const auth = Object.values(config).every(Boolean)
  ? initializeAuth(initializeApp(config), { persistence: inMemoryPersistence })
  : null

export default function App() {
  const [portal, setPortal] = useState(null)
  const [notice, setNotice] = useState('')

  useEffect(() => {
    if (!portal?.checkAccess) return
    const check = () => portal.checkAccess().catch(() => {})
    const timer = window.setInterval(check, 30000)
    window.addEventListener('focus', check)
    return () => {
      window.clearInterval(timer)
      window.removeEventListener('focus', check)
    }
  }, [portal])

  async function login(email, password) {
    setNotice('')
    if (!auth) throw new Error('Configure Firebase in admin/.env.local and restart the portal.')
    let session
    try {
      const { user } = await signInWithEmailAndPassword(auth, email, password)
      session = await openPortal(user, () => logout(true))
      setPortal(session)
    } catch (error) {
      await signOut(auth)
      const code = error.code
      const reason = code === 'auth/network-request-failed'
        ? 'Cannot reach sign-in services. Check your connection and try again.'
        : code === 'auth/too-many-requests'
          ? 'Too many attempts. Wait a few minutes before signing in again.'
          : ['auth/invalid-credential', 'auth/invalid-login-credentials', 'auth/user-not-found', 'auth/wrong-password', 'auth/invalid-email'].includes(code)
            ? 'Email or password is incorrect. Check both fields and try again.'
            : code === 'admin/denied'
              ? 'This account does not have active administrator access.'
              : code?.startsWith('auth/')
                ? 'Sign-in is unavailable. Try again later.'
                : 'Cannot connect to the planner service. Check the server and retry.'
      throw new Error(reason, { cause: error })
    }

    function logout(expired) {
      if (!session) return
      session.close()
      session = null
      setPortal(null)
      setNotice(expired ? 'Access expired. Sign in again.' : '')
      void signOut(auth)
    }
    session.logout = () => logout(false)
    session.finish = () => {
      logout(false)
      setNotice('Transfer complete. Sign in again to open the admin portal.')
    }
  }

  if (portal?.incoming) return <AcceptHandover portal={portal} />
  if (!portal) return <LoginPage login={login} notice={notice} />
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/admin" element={<AdminLayout portal={portal} />}>
          <Route index element={<OverviewPage />} />
          <Route path="users" element={<UserManagementPage />} />
          <Route path="facilities" element={<FacilityManagementPage />} />
          <Route path="actions" element={<ActionHistoryPage />} />
        </Route>
        <Route path="*" element={<Navigate to="/admin" replace />} />
      </Routes>
    </BrowserRouter>
  )
}
