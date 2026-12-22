import { createContext, useContext, useEffect, useState, useCallback } from 'react';
import { api } from '../api/client.js';
import { useAuth } from '../auth/AuthContext.jsx';

const AppSettingsContext = createContext(null);

export function AppSettingsProvider({ children }) {
  const { status, isAdmin } = useAuth();
  const [settings, setSettings] = useState(null);
  const [error, setError] = useState(null);

  const refresh = useCallback(() => {
    if (status !== 'authenticated' || !isAdmin) {
      return Promise.resolve(null);
    }
    return api.get('/api/admin/settings')
      .then((data) => { setSettings(data); setError(null); return data; })
      .catch((e) => { setError(e.message || "Sozlamalarni yuklab bo'lmadi"); throw e; });
  }, [status, isAdmin]);

  useEffect(() => {
    if (status === 'authenticated' && isAdmin) {
      refresh().catch(() => {});
    } else {
      setSettings(null);
      setError(null);
    }
  }, [status, isAdmin, refresh]);

  return (
    <AppSettingsContext.Provider
      value={{
        settings,
        error,
        refresh,
        walletEnabled: settings?.walletEnabled ?? false,
        starsEnabled: settings?.starsEnabled ?? false,
      }}
    >
      {children}
    </AppSettingsContext.Provider>
  );
}

export function useAppSettings() {
  const ctx = useContext(AppSettingsContext);
  if (!ctx) throw new Error('useAppSettings must be used within AppSettingsProvider');
  return ctx;
}
