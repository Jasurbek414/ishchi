import { useEffect, useState } from 'react';
import { Briefcase, Download, Send, Star, Users, Wallet } from 'lucide-react';
import { api, ApiError } from '../api/client.js';
import { useAppSettings } from '../settings/AppSettingsContext.jsx';
import { KpiCard, PageHeader } from '../components/AdminUI.jsx';

export default function AnalyticsPage() {
  const { walletEnabled, starsEnabled } = useAppSettings();
  const [days, setDays] = useState(30);
  const [stats, setStats] = useState(null);
  const [mapStats, setMapStats] = useState(null);
  const [error, setError] = useState(null);

  useEffect(() => {
    setError(null);
    Promise.all([
      api.get('/api/admin/stats', { days }),
      api.get('/api/admin/map/stats').catch(() => null),
    ])
      .then(([s, m]) => {
        setStats(s);
        setMapStats(m);
      })
      .catch((e) => setError(e instanceof ApiError ? e.message : "Hisobotni yuklab bo'lmadi"));
  }, [days]);

  function exportCsv() {
    if (!stats?.userGrowthSeries?.length) return;
    const rows = [
      ['Sana', "Yangi ro'yxatdan o'tganlar", 'Faol foydalanuvchilar'].join(','),
      ...stats.userGrowthSeries.map((r) => [r.date, r.newUsers, r.activeUsers].join(',')),
    ];
    const blob = new Blob([rows.join('\n')], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `ishchi-analitika-${days}kun.csv`;
    a.click();
    URL.revokeObjectURL(url);
  }

  return (
    <div className="space-y-4">
      <PageHeader
        title="Hisobotlar va analitika"
        subtitle="Kunlik o'sish, hududlar bo'yicha taqsimot va platforma ko'rsatkichlari"
        actions={
          <>
            <select className="select" value={days} onChange={(e) => setDays(Number(e.target.value))}>
              <option value={7}>So&apos;nggi 7 kun</option>
              <option value={30}>So&apos;nggi 30 kun</option>
              <option value={90}>So&apos;nggi 90 kun</option>
            </select>
            <button
              type="button"
              onClick={exportCsv}
              disabled={!stats?.userGrowthSeries?.length}
              className="btn btn-primary inline-flex items-center gap-1.5"
            >
              <Download size={15} /> CSV yuklash
            </button>
          </>
        }
      />

      {error && <div className="error-text">{error}</div>}
      {!stats && !error && <div className="card text-text-secondary">Yuklanmoqda...</div>}

      {stats && (
        <>
          <div className="grid grid-cols-2 lg:grid-cols-3 xl:grid-cols-6 gap-3">
            <KpiCard
              compact
              icon={Users}
              tone="blue"
              label="Jami foydalanuvchilar"
              value={stats.totalUsers.toLocaleString('uz-UZ')}
              sub={
                <span className="text-emerald-600">
                  {stats.usersGrowthPct >= 0 ? `+${stats.usersGrowthPct}%` : `${stats.usersGrowthPct}%`}
                </span>
              }
            />
            <KpiCard
              compact
              icon={Users}
              tone="amber"
              label="Ishchilar"
              value={stats.totalWorkers.toLocaleString('uz-UZ')}
              sub={<span className="text-text-secondary">Faol: {stats.activeWorkers}</span>}
            />
            <KpiCard
              compact
              icon={Briefcase}
              tone="indigo"
              label="Ish beruvchilar"
              value={stats.totalEmployers.toLocaleString('uz-UZ')}
            />
            <KpiCard
              compact
              icon={Briefcase}
              tone="emerald"
              label="Jami buyurtmalar"
              value={stats.totalJobs.toLocaleString('uz-UZ')}
              sub={<span className="text-text-secondary">Faol: {stats.activeJobs}</span>}
            />
            <KpiCard
              compact
              icon={Send}
              tone="blue"
              label="Telegram ulanganlar"
              value={stats.telegramLinkedUsers.toLocaleString('uz-UZ')}
            />
            {(walletEnabled || starsEnabled) && (
              <KpiCard
                compact
                icon={walletEnabled ? Wallet : Star}
                tone="emerald"
                label={walletEnabled ? 'Hamyon balansi' : 'Yulduzchalar'}
                value={
                  walletEnabled
                    ? `${Number(stats.walletTotalBalance || 0).toLocaleString('uz-UZ')} so'm`
                    : `${Number(stats.totalStarsBalance || 0).toLocaleString('uz-UZ')} ★`
                }
              />
            )}
          </div>

          {mapStats?.regions?.length > 0 && (
            <div className="card">
              <h3 className="mt-0 mx-0 mb-4">Hududlar bo&apos;yicha faollik</h3>
              <div className="table-wrap cards">
                <table>
                  <thead>
                    <tr>
                      <th>Hudud</th>
                      <th>Ishchilar</th>
                      <th>Faol e&apos;lonlar</th>
                      <th>Holat</th>
                    </tr>
                  </thead>
                  <tbody>
                    {mapStats.regions.map((r) => (
                      <tr key={r.regionId}>
                        <td data-label="Hudud"><strong>{r.regionName}</strong></td>
                        <td data-label="Ishchilar">{Number(r.workerCount || 0).toLocaleString('uz-UZ')}</td>
                        <td data-label="Faol e'lonlar">{Number(r.activeJobCount || 0).toLocaleString('uz-UZ')}</td>
                        <td data-label="Holat">
                          <span className="badge badge-neutral">{r.operationMode || 'FULL_ACCESS'}</span>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}

          <div className="card">
            <h3 className="mt-0 mx-0 mb-4">Kunlik o&apos;sish jadvali (oxirgi {days} kun)</h3>
            <div className="table-wrap cards">
              <table>
                <thead>
                  <tr>
                    <th>Sana</th>
                    <th>Yangi ro&apos;yxatdan o&apos;tganlar</th>
                    <th>Faol sessiyalar</th>
                  </tr>
                </thead>
                <tbody>
                  {[...(stats.userGrowthSeries || [])].reverse().slice(0, 15).map((row) => (
                    <tr key={row.date}>
                      <td data-label="Sana">{row.date} ({row.label})</td>
                      <td data-label="Yangi ro'yxatdan o'tganlar"><strong>+{row.newUsers}</strong></td>
                      <td data-label="Faol sessiyalar">{row.activeUsers}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </>
      )}
    </div>
  );
}
