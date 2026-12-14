import { HashRouter, Routes, Route } from 'react-router-dom';
import { AuthProvider } from './auth/AuthContext.jsx';
import { AppSettingsProvider } from './settings/AppSettingsContext.jsx';
import ProtectedRoute from './components/ProtectedRoute.jsx';
import Layout from './components/Layout.jsx';
import LoginPage from './pages/LoginPage.jsx';
import DashboardPage from './pages/DashboardPage.jsx';
import CallCenterPage from './pages/CallCenterPage.jsx';
import MapManagementPage from './pages/MapManagementPage.jsx';
import UsersPage from './pages/UsersPage.jsx';
import NotificationsPage from './pages/NotificationsPage.jsx';
import JobsPage from './pages/JobsPage.jsx';
import ProfessionsPage from './pages/ProfessionsPage.jsx';
import PromoBannersPage from './pages/PromoBannersPage.jsx';
import TelegramPage from './pages/TelegramPage.jsx';
import WalletPage from './pages/WalletPage.jsx';
import SettingsPage from './pages/SettingsPage.jsx';
import LandingPage from './pages/LandingPage.jsx';
import ReportsPage from './pages/ReportsPage.jsx';
import EmergencyPage from './pages/EmergencyPage.jsx';
import AnalyticsPage from './pages/AnalyticsPage.jsx';
import { ToastProvider } from './components/Toast.jsx';

export default function App() {
  return (
    <ToastProvider>
      <AuthProvider>
        <HashRouter>
        <Routes>
          <Route path="/login" element={<LoginPage />} />
          <Route
            path="/"
            element={
              <ProtectedRoute>
                <AppSettingsProvider>
                  <Layout />
                </AppSettingsProvider>
              </ProtectedRoute>
            }
          >
            <Route index element={<DashboardPage />} />
            <Route path="call-center" element={<CallCenterPage />} />
            <Route path="map" element={<MapManagementPage />} />
            <Route path="users" element={<UsersPage />} />
            <Route path="notifications" element={<NotificationsPage />} />
            <Route path="emergency" element={<EmergencyPage />} />
            <Route path="jobs" element={<JobsPage />} />
            <Route path="professions" element={<ProfessionsPage />} />
            <Route path="promo-banners" element={<PromoBannersPage />} />
            <Route path="reports" element={<ReportsPage />} />
            <Route path="telegram" element={<TelegramPage />} />
            <Route path="wallet" element={<WalletPage />} />
            <Route path="landing" element={<LandingPage />} />
            <Route path="analytics" element={<AnalyticsPage />} />
            <Route path="settings" element={<SettingsPage />} />
          </Route>
        </Routes>
        </HashRouter>
      </AuthProvider>
    </ToastProvider>
  );
}
