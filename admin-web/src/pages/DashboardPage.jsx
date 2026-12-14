import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { api, ApiError } from '../api/client.js';
import { useAppSettings } from '../settings/AppSettingsContext.jsx';
import {
  AlertTriangle,
  Briefcase,
  Calendar,
  CheckCircle2,
  ChevronRight,
  FileCheck,
  HardHat,
  MessageSquare,
  ShieldCheck,
  Star,
  TrendingDown,
  TrendingUp,
  Users,
  Wallet,
} from 'lucide-react';

const STATUS_META = {
  ACTIVE: { label: 'Faol', color: '#22C55E', pillClass: 'bg-emerald-500/12 text-emerald-600 dark:text-emerald-400' },
  IN_PROGRESS: { label: 'Jarayonda', color: '#3B82F6', pillClass: 'bg-blue-500/12 text-blue-600 dark:text-blue-400' },
  COMPLETED: { label: 'Bajarilgan', color: '#F59E0B', pillClass: 'bg-amber-500/12 text-amber-600 dark:text-amber-400' },
  CANCELLED: { label: 'Bekor qilingan', color: '#94A3B8', pillClass: 'bg-slate-500/15 text-slate-600 dark:text-slate-300' },
  EXPIRED: { label: 'Muddati tugagan', color: '#8B5CF6', pillClass: 'bg-violet-500/12 text-violet-600 dark:text-violet-400' },
};

const STATUS_ORDER = ['ACTIVE', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED', 'EXPIRED'];

function relativeTimeUz(iso) {
  if (!iso) return '—';
  const diffSec = Math.max(0, Math.floor((Date.now() - new Date(iso).getTime()) / 1000));
  if (diffSec < 60) return 'Hozirgina';
  const min = Math.floor(diffSec / 60);
  if (min < 60) return `${min} daqiqa oldin`;
  const hrs = Math.floor(min / 60);
  if (hrs < 24) return `${hrs} soat oldin`;
  const days = Math.floor(hrs / 24);
  if (days === 1) return 'Kecha';
  if (days < 30) return `${days} kun oldin`;
  return new Date(iso).toLocaleDateString('uz-UZ');
}

function initialsOf(name, phone) {
  const clean = (name || '').trim();
  if (clean) {
    const parts = clean.split(/\s+/);
    if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase();
    return clean.slice(0, 2).toUpperCase();
  }
  return (phone || 'U').slice(-2);
}

function GrowthChart({ series }) {
  const [hoverIdx, setHoverIdx] = useState(null);
  if (!series || series.length === 0) {
    return <div className="empty-state">Ma'lumot yetarli emas</div>;
  }

  const width = 680;
  const height = 220;
  const padL = 40;
  const padR = 14;
  const padT = 14;
  const padB = 28;
  const plotW = width - padL - padR;
  const plotH = height - padT - padB;

  const rawMax = Math.max(
    4,
    ...series.map((d) => Math.max(d.newUsers || 0, d.activeUsers || 0))
  );
  const yMax = Math.ceil(rawMax * 1.25);

  const xAt = (i) =>
    series.length === 1 ? padL + plotW / 2 : padL + (i / (series.length - 1)) * plotW;
  const yAt = (v) => padT + plotH - ((v || 0) / yMax) * plotH;

  const buildPath = (key) =>
    series
      .map((pt, i) => `${i === 0 ? 'M' : 'L'} ${xAt(i).toFixed(1)} ${yAt(pt[key]).toFixed(1)}`)
      .join(' ');

  const buildArea = (key) => {
    const line = buildPath(key);
    const lastX = xAt(series.length - 1).toFixed(1);
    const firstX = xAt(0).toFixed(1);
    const baseY = (padT + plotH).toFixed(1);
    return `${line} L ${lastX} ${baseY} L ${firstX} ${baseY} Z`;
  };

  const yTicks = [0, 0.25, 0.5, 0.75, 1].map((t) => Math.round(t * yMax));
  const labelStep = Math.max(1, Math.floor(series.length / 8));
  const activePoint = hoverIdx != null ? series[hoverIdx] : null;

  return (
    <div className="relative select-none">
      <svg viewBox={`0 0 ${width} ${height}`} className="w-full h-[220px] overflow-visible">
        <defs>
          <linearGradient id="gradActiveUsers" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor="#60A5FA" stopOpacity="0.24" />
            <stop offset="100%" stopColor="#60A5FA" stopOpacity="0.01" />
          </linearGradient>
          <linearGradient id="gradNewUsers" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor="#1D4ED8" stopOpacity="0.22" />
            <stop offset="100%" stopColor="#1D4ED8" stopOpacity="0.01" />
          </linearGradient>
        </defs>

        {yTicks.map((val, idx) => {
          const y = yAt(val);
          return (
            <g key={idx}>
              <line
                x1={padL}
                y1={y}
                x2={width - padR}
                y2={y}
                stroke="currentColor"
                className="text-line"
                strokeDasharray={idx === 0 ? undefined : '4 4'}
                strokeWidth="1"
              />
              <text
                x={padL - 8}
                y={y + 4}
                textAnchor="end"
                className="fill-text-secondary text-[10.5px]"
              >
                {val}
              </text>
            </g>
          );
        })}

        <path d={buildArea('activeUsers')} fill="url(#gradActiveUsers)" />
        <path d={buildArea('newUsers')} fill="url(#gradNewUsers)" />

        <path
          d={buildPath('activeUsers')}
          fill="none"
          stroke="#60A5FA"
          strokeWidth="2.4"
          strokeLinejoin="round"
          strokeLinecap="round"
        />
        <path
          d={buildPath('newUsers')}
          fill="none"
          stroke="#1D4ED8"
          strokeWidth="2.6"
          strokeLinejoin="round"
          strokeLinecap="round"
        />

        {series.map((pt, i) => {
          const cx = xAt(i);
          const showLabel = i % labelStep === 0 || i === series.length - 1;
          const isHovered = hoverIdx === i;
          return (
            <g key={pt.date}>
              {showLabel && (
                <text
                  x={cx}
                  y={height - 6}
                  textAnchor="middle"
                  className="fill-text-secondary text-[10.5px]"
                >
                  {pt.label}
                </text>
              )}
              {isHovered && (
                <>
                  <line
                    x1={cx}
                    y1={padT}
                    x2={cx}
                    y2={padT + plotH}
                    stroke="#2563EB"
                    strokeDasharray="3 3"
                    strokeWidth="1.2"
                  />
                  <circle cx={cx} cy={yAt(pt.activeUsers)} r="4.5" fill="#60A5FA" stroke="#fff" strokeWidth="1.8" />
                  <circle cx={cx} cy={yAt(pt.newUsers)} r="4.5" fill="#1D4ED8" stroke="#fff" strokeWidth="1.8" />
                </>
              )}
              <rect
                x={cx - plotW / Math.max(2, series.length * 2)}
                y={padT}
                width={plotW / Math.max(1, series.length)}
                height={plotH}
                fill="transparent"
                onMouseEnter={() => setHoverIdx(i)}
                onMouseLeave={() => setHoverIdx(null)}
              />
            </g>
          );
        })}
      </svg>

      {activePoint && (
        <div
          className="pointer-events-none absolute top-2 bg-surface border border-line rounded-xl px-3 py-2 shadow-lg text-[12px] z-10"
          style={{
            left: `${Math.min(76, Math.max(8, (hoverIdx / Math.max(1, series.length - 1)) * 84))}%`,
          }}
        >
          <div className="font-bold text-text mb-1">{activePoint.label}</div>
          <div className="flex items-center gap-1.5 text-text-secondary">
            <span className="w-2 h-2 rounded-full bg-[#1D4ED8]" />
            Yangi: <strong className="text-text">{activePoint.newUsers}</strong>
          </div>
          <div className="flex items-center gap-1.5 text-text-secondary">
            <span className="w-2 h-2 rounded-full bg-[#60A5FA]" />
            Faol: <strong className="text-text">{activePoint.activeUsers}</strong>
          </div>
        </div>
      )}
    </div>
  );
}

function JobsDonutChart({ jobsByStatus, totalJobs, onSelectStatus }) {
  const entries = STATUS_ORDER.map((status) => ({
    status,
    count: jobsByStatus?.[status] ?? 0,
    ...(STATUS_META[status] || { label: status, color: '#94A3B8' }),
  }));
  const sum = entries.reduce((acc, e) => acc + e.count, 0) || totalJobs || 0;
  const r = 54;
  const c = 2 * Math.PI * r;
  let offset = 0;

  return (
    <div className="flex flex-col sm:flex-row items-center gap-5">
      <div className="relative w-[144px] h-[144px] shrink-0">
        <svg viewBox="0 0 144 144" className="w-full h-full -rotate-90">
          <circle cx="72" cy="72" r={r} fill="none" stroke="currentColor" className="text-line/70" strokeWidth="18" />
          {sum > 0 &&
            entries.map((item) => {
              if (item.count <= 0) return null;
              const dash = (item.count / sum) * c;
              const seg = (
                <circle
                  key={item.status}
                  cx="72"
                  cy="72"
                  r={r}
                  fill="none"
                  stroke={item.color}
                  strokeWidth="18"
                  strokeDasharray={`${dash} ${c - dash}`}
                  strokeDashoffset={-offset}
                  className="cursor-pointer transition-opacity hover:opacity-80"
                  onClick={() => onSelectStatus(item.status)}
                />
              );
              offset += dash;
              return seg;
            })}
        </svg>
        <div className="absolute inset-0 flex flex-col items-center justify-center pointer-events-none">
          <div className="text-[22px] font-extrabold text-text leading-none">
            {sum.toLocaleString('uz-UZ')}
          </div>
          <div className="text-[11.5px] font-medium text-text-secondary mt-1">jami</div>
        </div>
      </div>

      <div className="flex-1 w-full space-y-2">
        {entries.map((item) => {
          const pct = sum > 0 ? ((item.count / sum) * 100).toFixed(1) : '0.0';
          return (
            <button
              key={item.status}
              type="button"
              onClick={() => onSelectStatus(item.status)}
              className="w-full flex items-center justify-between gap-2 px-2 py-1 rounded-lg bg-transparent border-0 hover:bg-bg cursor-pointer text-left"
            >
              <span className="flex items-center gap-2 text-[13px] text-text min-w-0">
                <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ background: item.color }} />
                <span className="truncate">{item.label}</span>
              </span>
              <span className="text-[12.5px] whitespace-nowrap">
                <strong className="text-text">{item.count.toLocaleString('uz-UZ')}</strong>{' '}
                <span className="text-text-secondary">({pct}%)</span>
              </span>
            </button>
          );
        })}
      </div>
    </div>
  );
}

function GrowthBadge({ pct, subtitle }) {
  if (pct == null) return null;
  const positive = pct >= 0;
  return (
    <div
      className={`inline-flex items-center gap-1 text-[12px] font-bold mt-1.5 ${
        positive ? 'text-emerald-600 dark:text-emerald-400' : 'text-rose-600 dark:text-rose-400'
      }`}
    >
      {positive ? <TrendingUp size={13} /> : <TrendingDown size={13} />}
      <span>{positive ? `+${pct}%` : `${pct}%`}</span>
      {subtitle && <span className="text-text-secondary font-medium">{subtitle}</span>}
    </div>
  );
}

export default function DashboardPage() {
  const { walletEnabled, starsEnabled } = useAppSettings();
  const navigate = useNavigate();
  const [days, setDays] = useState(30);
  const [stats, setStats] = useState(null);
  const [error, setError] = useState(null);

  useEffect(() => {
    setError(null);
    api.get('/api/admin/stats', { days })
      .then(setStats)
      .catch((e) => setError(e instanceof ApiError ? e.message : "Statistikani yuklab bo'lmadi"));
  }, [days]);

  const moderationTotal =
    (stats?.unverifiedWorkers || 0) +
    (stats?.pendingContracts || 0) +
    (stats?.openReports || 0) +
    (stats?.pendingFeedback || 0) +
    (stats?.openTickets || 0);

  return (
    <div className="space-y-5">
      {/* Header Row */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="m-0 text-[24px] font-extrabold text-text tracking-tight">Boshqaruv paneli</h1>
          <p className="mt-1 mb-0 text-[13.5px] text-text-secondary">
            Platforma faoliyati va asosiy ko&apos;rsatkichlar
          </p>
        </div>

        <div className="flex items-center gap-2 bg-surface border border-line rounded-xl px-3 py-1.5 shadow-xs">
          <Calendar size={15} className="text-text-secondary" />
          <select
            value={days}
            onChange={(e) => setDays(Number(e.target.value))}
            className="bg-transparent border-0 outline-none text-[13px] font-semibold text-text cursor-pointer pr-1"
          >
            <option value={7}>So&apos;nggi 7 kun</option>
            <option value={30}>So&apos;nggi 30 kun</option>
            <option value={90}>So&apos;nggi 90 kun</option>
          </select>
        </div>
      </div>

      {error && <div className="error-text">{error}</div>}
      {!stats && !error && <div className="card text-text-secondary">Yuklanmoqda...</div>}

      {stats && (
        <>
          {/* 4 Pastel KPI Cards */}
          <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
            {/* Total Users */}
            <button
              type="button"
              onClick={() => navigate('/users')}
              className="text-left rounded-2xl border border-blue-200/70 dark:border-blue-800/40 bg-gradient-to-br from-[#EFF6FF] to-[#F8FAFF] dark:from-blue-950/40 dark:to-surface p-4 cursor-pointer transition-all hover:shadow-md"
            >
              <div className="flex items-center gap-3.5">
                <div className="w-12 h-12 rounded-2xl bg-blue-500/12 text-[#2563EB] flex items-center justify-center shrink-0">
                  <Users size={22} />
                </div>
                <div className="min-w-0">
                  <div className="text-[12.5px] font-semibold text-text-secondary">Jami foydalanuvchilar</div>
                  <div className="text-[26px] font-extrabold text-text leading-tight mt-0.5">
                    {Number(stats.totalUsers || 0).toLocaleString('uz-UZ')}
                  </div>
                  <GrowthBadge pct={stats.usersGrowthPct} subtitle={`bugun +${stats.newUsersToday || 0}`} />
                </div>
              </div>
            </button>

            {/* Active Workers */}
            <button
              type="button"
              onClick={() => navigate('/users', { state: { role: 'WORKER' } })}
              className="text-left rounded-2xl border border-amber-200/70 dark:border-amber-800/40 bg-gradient-to-br from-[#FFFBEB] to-[#FFFDF5] dark:from-amber-950/35 dark:to-surface p-4 cursor-pointer transition-all hover:shadow-md"
            >
              <div className="flex items-center gap-3.5">
                <div className="w-12 h-12 rounded-2xl bg-amber-500/15 text-[#D97706] flex items-center justify-center shrink-0">
                  <HardHat size={22} />
                </div>
                <div className="min-w-0">
                  <div className="text-[12.5px] font-semibold text-text-secondary">Faol ustalar</div>
                  <div className="text-[26px] font-extrabold text-text leading-tight mt-0.5">
                    {Number(stats.activeWorkers ?? stats.totalWorkers ?? 0).toLocaleString('uz-UZ')}
                  </div>
                  <GrowthBadge pct={stats.workersGrowthPct} subtitle={`jami ${stats.totalWorkers || 0}`} />
                </div>
              </div>
            </button>

            {/* Total Jobs */}
            <button
              type="button"
              onClick={() => navigate('/jobs')}
              className="text-left rounded-2xl border border-violet-200/70 dark:border-violet-800/40 bg-gradient-to-br from-[#F5F3FF] to-[#FAF9FF] dark:from-violet-950/35 dark:to-surface p-4 cursor-pointer transition-all hover:shadow-md"
            >
              <div className="flex items-center gap-3.5">
                <div className="w-12 h-12 rounded-2xl bg-violet-500/15 text-[#7C3AED] flex items-center justify-center shrink-0">
                  <Briefcase size={22} />
                </div>
                <div className="min-w-0">
                  <div className="text-[12.5px] font-semibold text-text-secondary">Jami buyurtmalar</div>
                  <div className="text-[26px] font-extrabold text-text leading-tight mt-0.5">
                    {Number(stats.totalJobs ?? stats.activeJobs ?? 0).toLocaleString('uz-UZ')}
                  </div>
                  <GrowthBadge pct={stats.jobsGrowthPct} subtitle={`faol ${stats.activeJobs || 0}`} />
                </div>
              </div>
            </button>

            {/* Wallet Balance / Stars / Telegram */}
            <button
              type="button"
              onClick={() => navigate(walletEnabled || starsEnabled ? '/wallet' : '/telegram')}
              className="text-left rounded-2xl border border-emerald-200/70 dark:border-emerald-800/40 bg-gradient-to-br from-[#ECFDF5] to-[#F6FEF9] dark:from-emerald-950/35 dark:to-surface p-4 cursor-pointer transition-all hover:shadow-md"
            >
              <div className="flex items-center gap-3.5">
                <div className="w-12 h-12 rounded-2xl bg-emerald-500/15 text-[#059669] flex items-center justify-center shrink-0">
                  {walletEnabled ? <Wallet size={22} /> : starsEnabled ? <Star size={22} /> : <CheckCircle2 size={22} />}
                </div>
                <div className="min-w-0">
                  <div className="text-[12.5px] font-semibold text-text-secondary">
                    {walletEnabled
                      ? 'Hamyonlar aylanmasi'
                      : starsEnabled
                        ? 'Jami yulduzchalar'
                        : 'Telegram ulanganlar'}
                  </div>
                  <div className="text-[23px] font-extrabold text-text leading-tight mt-0.5 truncate">
                    {walletEnabled
                      ? `${Number(stats.walletTotalBalance || 0).toLocaleString('uz-UZ')} so'm`
                      : starsEnabled
                        ? `${Number(stats.totalStarsBalance || 0).toLocaleString('uz-UZ')} ★`
                        : Number(stats.telegramLinkedUsers || 0).toLocaleString('uz-UZ')}
                  </div>
                  <div className="text-[12px] font-semibold text-emerald-600 dark:text-emerald-400 mt-1.5">
                    {walletEnabled
                      ? 'Pullik tizim faol'
                      : starsEnabled
                        ? 'Yulduzcha tizimi faol'
                        : `Bepul rejim · bugun +${stats.newJobsToday || 0} buyurtma`}
                  </div>
                </div>
              </div>
            </button>
          </div>

          {/* Middle Charts Row */}
          <div className="grid grid-cols-1 xl:grid-cols-[1.65fr_1fr] gap-4">
            <div className="card">
              <div className="flex flex-wrap items-center justify-between gap-2 mb-3">
                <div>
                  <h3 className="m-0 text-[16px] font-extrabold text-text">Foydalanuvchilar o&apos;sishi</h3>
                </div>
                <div className="flex items-center gap-4 text-[12px] text-text-secondary">
                  <span className="inline-flex items-center gap-1.5">
                    <span className="w-2.5 h-2.5 rounded-full bg-[#1D4ED8]" />
                    Yangi ro&apos;yxatdan o&apos;tganlar
                  </span>
                  <span className="inline-flex items-center gap-1.5">
                    <span className="w-2.5 h-2.5 rounded-full bg-[#60A5FA]" />
                    Faol foydalanuvchilar
                  </span>
                  <button
                    type="button"
                    onClick={() => navigate('/analytics')}
                    className="bg-transparent border-0 text-primary font-bold text-[12.5px] cursor-pointer flex items-center gap-0.5 p-0"
                  >
                    Batafsil <ChevronRight size={14} />
                  </button>
                </div>
              </div>
              <GrowthChart series={stats.userGrowthSeries || []} />
            </div>

            <div className="card flex flex-col justify-between">
              <div className="flex items-center justify-between mb-3">
                <h3 className="m-0 text-[16px] font-extrabold text-text">Buyurtmalar holati</h3>
                <button
                  type="button"
                  onClick={() => navigate('/jobs')}
                  className="bg-transparent border-0 text-primary font-bold text-[12.5px] cursor-pointer flex items-center gap-0.5 p-0"
                >
                  Batafsil <ChevronRight size={14} />
                </button>
              </div>
              <JobsDonutChart
                jobsByStatus={stats.jobsByStatus}
                totalJobs={stats.totalJobs}
                onSelectStatus={(status) => navigate('/jobs', { state: { status } })}
              />
            </div>
          </div>

          {/* Bottom 3-Column Row */}
          <div className="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-[1.25fr_1.1fr_0.95fr] gap-4">
            {/* Recent Jobs */}
            <div className="card">
              <div className="flex items-center justify-between mb-3">
                <h3 className="m-0 text-[15.5px] font-extrabold text-text">So&apos;nggi buyurtmalar</h3>
                <button
                  type="button"
                  onClick={() => navigate('/jobs')}
                  className="bg-transparent border-0 text-primary font-bold text-[12.5px] cursor-pointer flex items-center gap-0.5 p-0"
                >
                  Barchasini ko&apos;rish <ChevronRight size={14} />
                </button>
              </div>
              {(!stats.recentJobs || stats.recentJobs.length === 0) ? (
                <div className="empty-state py-6">Buyurtmalar yo&apos;q</div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full border-collapse text-[12.5px] min-w-[420px]">
                    <thead>
                      <tr>
                        <th className="py-2 px-2 text-left text-[11px] text-text-secondary">#</th>
                        <th className="py-2 px-2 text-left text-[11px] text-text-secondary">Buyurtma nomi</th>
                        <th className="py-2 px-2 text-left text-[11px] text-text-secondary">Hudud</th>
                        <th className="py-2 px-2 text-left text-[11px] text-text-secondary">Narx</th>
                        <th className="py-2 px-2 text-left text-[11px] text-text-secondary">Holat</th>
                      </tr>
                    </thead>
                    <tbody>
                      {stats.recentJobs.map((job) => {
                        const meta = STATUS_META[job.status] || {
                          label: job.status,
                          pillClass: 'bg-slate-500/15 text-slate-600',
                        };
                        return (
                          <tr
                            key={job.id}
                            onClick={() => navigate('/jobs', { state: { search: job.title } })}
                            className="cursor-pointer hover:bg-bg/70 transition-colors"
                          >
                            <td className="py-2.5 px-2 text-text-secondary font-semibold">#{job.id}</td>
                            <td className="py-2.5 px-2 font-semibold text-text max-w-[160px] truncate whitespace-nowrap">
                              {job.title}
                            </td>
                            <td className="py-2.5 px-2 text-text-secondary">{job.regionName || '—'}</td>
                            <td className="py-2.5 px-2 font-bold text-text whitespace-nowrap">
                              {Number(job.payment || 0).toLocaleString('uz-UZ')} so&apos;m
                            </td>
                            <td className="py-2.5 px-2">
                              <span className={`inline-block px-2 py-0.5 rounded-full text-[11px] font-bold ${meta.pillClass}`}>
                                {meta.label}
                              </span>
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </div>

            {/* Recent Users */}
            <div className="card">
              <div className="flex items-center justify-between mb-3">
                <h3 className="m-0 text-[15.5px] font-extrabold text-text">So&apos;nggi ro&apos;yxatdan o&apos;tganlar</h3>
                <button
                  type="button"
                  onClick={() => navigate('/users')}
                  className="bg-transparent border-0 text-primary font-bold text-[12.5px] cursor-pointer flex items-center gap-0.5 p-0"
                >
                  Barchasini ko&apos;rish <ChevronRight size={14} />
                </button>
              </div>
              {(!stats.recentUsers || stats.recentUsers.length === 0) ? (
                <div className="empty-state py-6">Foydalanuvchilar yo&apos;q</div>
              ) : (
                <div className="divide-y divide-line">
                  {stats.recentUsers.map((u) => {
                    const isWorker = u.role === 'WORKER';
                    return (
                      <button
                        key={u.id}
                        type="button"
                        onClick={() => navigate('/users', { state: { search: u.phone } })}
                        className="w-full py-2.5 px-1 bg-transparent border-0 hover:bg-bg/70 rounded-xl cursor-pointer flex items-center justify-between gap-2 text-left"
                      >
                        <div className="flex items-center gap-2.5 min-w-0">
                          {u.avatarUrl ? (
                            <img
                              src={u.avatarUrl}
                              alt=""
                              className="w-9 h-9 rounded-full object-cover bg-bg shrink-0 border border-line"
                            />
                          ) : (
                            <div className="w-9 h-9 rounded-full bg-primary/15 text-primary font-bold text-[12px] flex items-center justify-center shrink-0">
                              {initialsOf(u.fullName, u.phone)}
                            </div>
                          )}
                          <div className="min-w-0">
                            <div className="flex items-center gap-1.5">
                              <span className="text-[13px] font-bold text-text truncate">
                                {u.fullName || u.phone}
                              </span>
                              <span
                                className={`px-1.5 py-0.5 rounded-md text-[10.5px] font-bold shrink-0 ${
                                  isWorker
                                    ? 'bg-blue-500/12 text-blue-600 dark:text-blue-400'
                                    : 'bg-amber-500/15 text-amber-700 dark:text-amber-400'
                                }`}
                              >
                                {isWorker ? 'Usta' : 'Buyurtmachi'}
                              </span>
                              {u.workerVerified && (
                                <ShieldCheck size={14} className="text-blue-500 shrink-0" title="Tasdiqlangan" />
                              )}
                            </div>
                            <div className="text-[11.5px] text-text-secondary truncate">
                              {u.regionName || u.phone}
                            </div>
                          </div>
                        </div>
                        <span className="text-[11.5px] text-text-secondary whitespace-nowrap shrink-0">
                          {relativeTimeUz(u.createdAt)}
                        </span>
                      </button>
                    );
                  })}
                </div>
              )}
            </div>

            {/* Moderation Tasks */}
            <div className="card">
              <div className="flex items-center justify-between mb-3">
                <h3 className="m-0 text-[15.5px] font-extrabold text-text">Moderatsiya vazifalari</h3>
                <span className="px-2.5 py-0.5 rounded-full text-[11.5px] font-extrabold bg-[#EF4444] text-white">
                  {moderationTotal}
                </span>
              </div>

              <div className="space-y-2.5">
                <button
                  type="button"
                  onClick={() => navigate('/users', { state: { role: 'WORKER', status: 'unverified' } })}
                  className="w-full px-3.5 py-3 rounded-xl bg-bg hover:bg-primary/8 border border-line/70 cursor-pointer flex items-center justify-between gap-2 text-left transition-colors"
                >
                  <span className="flex items-center gap-2.5 min-w-0">
                    <span className="w-8 h-8 rounded-lg bg-blue-500/12 text-blue-600 flex items-center justify-center shrink-0">
                      <ShieldCheck size={16} />
                    </span>
                    <span className="text-[13px] font-semibold text-text truncate">Usta tasdiqlash (KYC)</span>
                  </span>
                  <span className="flex items-center gap-1.5 shrink-0">
                    <span className="px-2 py-0.5 rounded-full text-[11px] font-bold bg-blue-500/15 text-blue-600">
                      {stats.unverifiedWorkers || 0}
                    </span>
                    <ChevronRight size={15} className="text-text-secondary" />
                  </span>
                </button>

                <button
                  type="button"
                  onClick={() => navigate('/emergency')}
                  className="w-full px-3.5 py-3 rounded-xl bg-bg hover:bg-primary/8 border border-line/70 cursor-pointer flex items-center justify-between gap-2 text-left transition-colors"
                >
                  <span className="flex items-center gap-2.5 min-w-0">
                    <span className="w-8 h-8 rounded-lg bg-violet-500/12 text-violet-600 flex items-center justify-center shrink-0">
                      <FileCheck size={16} />
                    </span>
                    <span className="text-[13px] font-semibold text-text truncate">Shartnoma arizalari</span>
                  </span>
                  <span className="flex items-center gap-1.5 shrink-0">
                    <span className="px-2 py-0.5 rounded-full text-[11px] font-bold bg-violet-500/15 text-violet-600">
                      {stats.pendingContracts || 0}
                    </span>
                    <ChevronRight size={15} className="text-text-secondary" />
                  </span>
                </button>

                <button
                  type="button"
                  onClick={() => navigate('/reports')}
                  className="w-full px-3.5 py-3 rounded-xl bg-bg hover:bg-primary/8 border border-line/70 cursor-pointer flex items-center justify-between gap-2 text-left transition-colors"
                >
                  <span className="flex items-center gap-2.5 min-w-0">
                    <span className="w-8 h-8 rounded-lg bg-rose-500/12 text-rose-600 flex items-center justify-center shrink-0">
                      <AlertTriangle size={16} />
                    </span>
                    <span className="text-[13px] font-semibold text-text truncate">Shikoyatlar ko&apos;rib chiqish</span>
                  </span>
                  <span className="flex items-center gap-1.5 shrink-0">
                    <span className="px-2 py-0.5 rounded-full text-[11px] font-bold bg-rose-500/15 text-rose-600">
                      {stats.openReports || 0}
                    </span>
                    <ChevronRight size={15} className="text-text-secondary" />
                  </span>
                </button>

                <button
                  type="button"
                  onClick={() => navigate('/call-center')}
                  className="w-full px-3.5 py-3 rounded-xl bg-bg hover:bg-primary/8 border border-line/70 cursor-pointer flex items-center justify-between gap-2 text-left transition-colors"
                >
                  <span className="flex items-center gap-2.5 min-w-0">
                    <span className="w-8 h-8 rounded-lg bg-amber-500/12 text-amber-600 flex items-center justify-center shrink-0">
                      <MessageSquare size={16} />
                    </span>
                    <span className="text-[13px] font-semibold text-text truncate">Chat va murojaatlar</span>
                  </span>
                  <span className="flex items-center gap-1.5 shrink-0">
                    <span className="px-2 py-0.5 rounded-full text-[11px] font-bold bg-amber-500/15 text-amber-600">
                      {(stats.pendingFeedback || 0) + (stats.openTickets || 0)}
                    </span>
                    <ChevronRight size={15} className="text-text-secondary" />
                  </span>
                </button>
              </div>
            </div>
          </div>
        </>
      )}
    </div>
  );
}
