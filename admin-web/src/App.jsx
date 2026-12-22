import { Suspense, lazy } from 'react';
import { HashRouter, Routes, Route } from 'react-router-dom';
import { AuthProvider } from './auth/AuthContext.jsx';
import { AppSettingsProvider } from './settings/AppSettingsContext.jsx';
import ProtectedRoute from './components/ProtectedRoute.jsx';
import Layout from './components/Layout.jsx';
import LoginPage from './pages/LoginPage.jsx';
import { ToastProvider } from './components/Toast.jsx';

const DashboardPage = lazy(() => import('./pages/DashboardPage.jsx'));
const CallCenterPage = lazy(() => import('./pages/CallCenterPage.jsx'));
const MapManagementPage = lazy(() => import('./pages/MapManagementPage.jsx'));
const UsersPage = lazy(() => import('./pages/UsersPage.jsx'));
const NotificationsPage = lazy(() => import('./pages/NotificationsPage.jsx'));
const JobsPage = lazy(() => import('./pages/JobsPage.jsx'));
const ProfessionsPage = lazy(() => import('./pages/ProfessionsPage.jsx'));
const PromoBannersPage = lazy(() => import('./pages/PromoBannersPage.jsx'));
const TelegramPage = lazy(() => import('./pages/TelegramPage.jsx'));
const WalletPage = lazy(() => import('./pages/WalletPage.jsx'));
const SettingsPage = lazy(() => import('./pages/SettingsPage.jsx'));
const LandingPage = lazy(() => import('./pages/LandingPage.jsx'));
const ReportsPage = lazy(() => import('./pages/ReportsPage.jsx'));
const EmergencyPage = lazy(() => import('./pages/EmergencyPage.jsx'));
const AnalyticsPage = lazy(() => import('./pages/AnalyticsPage.jsx'));

const ADMIN_ONLY = ['ADMIN'];

function AdminRoute({ children }) {
  return <ProtectedRoute allowedRoles={ADMIN_ONLY}>{children}</ProtectedRoute>;
}

const PageLoader = () => (
  <div className="p-10 text-center text-text-secondary text-[13.5px]">Sahifa yuklanmoqda...</div>
);

export default function App() {
  return (
    <ToastProvider>
      <AuthProvider>
        <HashRouter>
          <Suspense fallback={<PageLoader />}>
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
                <Route path="users" element={<AdminRoute><UsersPage /></AdminRoute>} />
                <Route path="notifications" element={<AdminRoute><NotificationsPage /></AdminRoute>} />
                <Route path="emergency" element={<AdminRoute><EmergencyPage /></AdminRoute>} />
                <Route path="jobs" element={<AdminRoute><JobsPage /></AdminRoute>} />
                <Route path="professions" element={<AdminRoute><ProfessionsPage /></AdminRoute>} />
                <Route path="promo-banners" element={<AdminRoute><PromoBannersPage /></AdminRoute>} />
                <Route path="reports" element={<AdminRoute><ReportsPage /></AdminRoute>} />
                <Route path="telegram" element={<AdminRoute><TelegramPage /></AdminRoute>} />
                <Route path="wallet" element={<AdminRoute><WalletPage /></AdminRoute>} />
                <Route path="landing" element={<AdminRoute><LandingPage /></AdminRoute>} />
                <Route path="analytics" element={<AdminRoute><AnalyticsPage /></AdminRoute>} />
                <Route path="settings" element={<AdminRoute><SettingsPage /></AdminRoute>} />
              </Route>
            </Routes>
          </Suspense>
        </HashRouter>
      </AuthProvider>
    </ToastProvider>
  );
}
