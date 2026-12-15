import { useState } from 'react'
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
      if (error.code?.startsWith('auth/')) throw new Error('Sign-in failed. Check your credentials and connection.', { cause: error })
      throw new Error('Check your administrator access and the planner API connection.', { cause: error })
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
  }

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
