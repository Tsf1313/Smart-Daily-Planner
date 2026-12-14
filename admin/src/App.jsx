import { lazy, Suspense } from 'react'
import LoginPage from './pages/LoginPage.jsx'

const PreviewApp = import.meta.env.DEV
  ? lazy(() => import('./pages/PreviewApp.jsx'))
  : null

function App() {
  if (!import.meta.env.DEV) {
    return <LoginPage />
  }

  return (
    <Suspense fallback={<div className="app-loading">Loading preview...</div>}>
      <PreviewApp />
    </Suspense>
  )
}

export default App
