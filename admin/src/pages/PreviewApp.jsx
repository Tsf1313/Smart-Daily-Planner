import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import AdminLayout from '../layouts/AdminLayout.jsx'
import ActionHistoryPage from './ActionHistoryPage.jsx'
import FacilityManagementPage from './FacilityManagementPage.jsx'
import LoginPage from './LoginPage.jsx'
import OverviewPage from './OverviewPage.jsx'
import UserManagementPage from './UserManagementPage.jsx'

function PreviewApp() {
  if (!import.meta.env.DEV) {
    return <LoginPage />
  }

  return (
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<LoginPage />} />
        <Route path="/preview" element={<AdminLayout />}>
          <Route index element={<OverviewPage />} />
          <Route path="users" element={<UserManagementPage />} />
          <Route path="facilities" element={<FacilityManagementPage />} />
          <Route path="actions" element={<ActionHistoryPage />} />
        </Route>
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  )
}

export default PreviewApp
