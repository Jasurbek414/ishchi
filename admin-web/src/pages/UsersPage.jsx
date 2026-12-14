import { useCallback, useEffect, useRef, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import {
  BadgeCheck,
  Ban,
  Briefcase,
  Calendar,
  Check,
  CheckCircle2,
  Clock,
  Copy,
  Download,
  FilterX,
  HardHat,
  MapPin,
  MessageSquare,
  MoreVertical,
  Phone,
  PhoneOff,
  Search,
  Send,
  ShieldCheck,
  Star,
  Trash2,
  UserCheck,
  Users,
  Wallet,
  X,
} from 'lucide-react';
import { api, ApiError } from '../api/client.js';
import { useAppSettings } from '../settings/AppSettingsContext.jsx';
import Modal from '../components/Modal';
import { useToast } from '../components/Toast.jsx';
import {
  DataPagination,
  formatDateTimeUz,
  formatShortDateUz,
  InspectorPanel,
  KpiCard,
  PageHeader,
  PillTabs,
} from '../components/AdminUI.jsx';
import { exportCsv } from '../utils/exportCsv.js';

const ROLE_LABELS = { WORKER: 'Usta', EMPLOYER: 'Ish beruvchi', ADMIN: 'Admin' };
const WORK_PREF_LABELS = { PERMANENT: 'Doimiy ish', DAILY: 'Kunlik ish', SPECIALIST: 'Mutaxassis' };

const ROLE_PILL = {
  WORKER: 'bg-blue-500/12 text-blue-600 dark:text-blue-400',
  EMPLOYER: 'bg-violet-500/12 text-violet-600 dark:text-violet-400',
  ADMIN: 'bg-amber-500/12 text-amber-600 dark:text-amber-400',
};

const fmt = (n) => Number(n ?? 0).toLocaleString('uz-UZ');

function initialsOf(user) {
  const parts = (user.fullName || '').trim().split(/\s+/).filter(Boolean);
  if (parts.length) return (parts[0][0] + (parts[1]?.[0] ?? '')).toUpperCase();
  return user.phone?.slice(-2) ?? '?';
}

function Avatar({ user, size = 38 }) {
  const [broken, setBroken] = useState(false);
  const box = { width: size, height: size, fontSize: Math.round(size * 0.36) };
  if (user.avatarUrl && !broken) {
    return (
      <img
        src={user.avatarUrl}
        alt=""
        style={box}
        onError={() => setBroken(true)}
        className="rounded-full object-cover shrink-0 bg-bg border border-line"
      />
    );
  }
  return (
    <span
      style={box}
      className="rounded-full shrink-0 grid place-items-center font-extrabold bg-primary/14 text-primary"
    >
      {initialsOf(user)}
    </span>
  );
}

function CopyPhone({ phone }) {
  const toast = useToast();
  return (
    <button
      type="button"
      title="Nusxa olish"
      onClick={(e) => {
        e.stopPropagation();
        navigator.clipboard?.writeText(phone).then(() => toast.success('Telefon nusxalandi'), () => {});
      }}
      className="bg-transparent border-0 p-1 rounded cursor-pointer text-text-secondary hover:text-primary"
    >
      <Copy size={13} />
    </button>
  );
}

function RowMenu({ user, walletEnabled, busy, onToggleActive, onToggleVerified, onWallet, onMessage, onDelete }) {
  const [open, setOpen] = useState(false);
  const ref = useRef(null);

  useEffect(() => {
    if (!open) return;
    const close = (e) => ref.current && !ref.current.contains(e.target) && setOpen(false);
    const esc = (e) => e.key === 'Escape' && setOpen(false);
    document.addEventListener('mousedown', close);
    document.addEventListener('keydown', esc);
    return () => {
      document.removeEventListener('mousedown', close);
      document.removeEventListener('keydown', esc);
    };
  }, [open]);

  if (user.role === 'ADMIN') return null;
  const item =
    'w-full flex items-center gap-2 px-3 py-2 text-[12.5px] font-medium text-left bg-transparent border-0 rounded-lg cursor-pointer hover:bg-bg disabled:opacity-50 font-sans';

  return (
    <div ref={ref} className="relative" onClick={(e) => e.stopPropagation()}>
      <button
        type="button"
        aria-label="Amallar"
        onClick={() => setOpen((o) => !o)}
        className="grid place-items-center w-8 h-8 rounded-lg border-0 bg-transparent hover:bg-bg cursor-pointer text-text-secondary hover:text-text"
      >
        <MoreVertical size={16} />
      </button>
      {open && (
        <div role="menu" className="absolute right-0 top-9 z-30 w-52 bg-surface border border-line rounded-xl shadow-xl p-1.5">
          {user.role === 'WORKER' && (
            <button
              role="menuitem"
              className={`${item} text-text`}
              disabled={busy}
              onClick={() => {
                setOpen(false);
                onToggleVerified(user);
              }}
            >
              <BadgeCheck size={15} className="text-emerald-600" />
              {user.workerVerified ? 'KYC tasdiqni olish' : 'KYC tasdiqlash'}
            </button>
          )}
          {walletEnabled && (
            <button
              role="menuitem"
              className={`${item} text-text`}
              onClick={() => {
                setOpen(false);
                onWallet(user);
              }}
            >
              <Wallet size={15} className="text-primary" />
              Hamyon va yulduzlar
            </button>
          )}
          {user.telegramLinked && (
            <button
              role="menuitem"
              className={`${item} text-text`}
              onClick={() => {
                setOpen(false);
                onMessage(user);
              }}
            >
              <Send size={14} className="text-primary" />
              Telegram xabar yuborish
            </button>
          )}
          <div className="h-px bg-line my-1" />
          <button
            role="menuitem"
            className={`${item} ${user.active ? 'text-danger' : 'text-emerald-600'}`}
            disabled={busy}
            onClick={() => {
              setOpen(false);
              onToggleActive(user);
            }}
          >
            {user.active ? <Ban size={15} /> : <UserCheck size={15} />}
            {user.active ? 'Bloklash' : 'Blokdan chiqarish'}
          </button>
          <button
            role="menuitem"
            className={`${item} text-danger`}
            disabled={busy}
            onClick={() => {
              setOpen(false);
              onDelete(user);
            }}
          >
            <Trash2 size={15} />
            O&apos;chirish
          </button>
        </div>
      )}
    </div>
  );
}

export default function UsersPage() {
  const toast = useToast();
  const { walletEnabled } = useAppSettings();
  const location = useLocation();

  const [tab, setTab] = useState(() => {
    if (location.state?.status === 'blocked') return 'BLOCKED';
    if (location.state?.role === 'WORKER' && location.state?.status === 'unverified') return 'KYC_PENDING';
    if (location.state?.role) return location.state.role;
    return 'ALL';
  });
  const [statusFilter, setStatusFilter] = useState(location.state?.status || '');
  const [kycFilter, setKycFilter] = useState('');
  const [regionId, setRegionId] = useState('');
  const [searchInput, setSearchInput] = useState(location.state?.search || '');
  const [search, setSearch] = useState(location.state?.search || '');
  const [page, setPage] = useState(0);
  const [pageSize, setPageSize] = useState(10);

  const [regions, setRegions] = useState([]);
  const [stats, setStats] = useState(null);
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [busyId, setBusyId] = useState(null);

  const [selectedUser, setSelectedUser] = useState(null);
  const [walletUser, setWalletUser] = useState(null);
  const [messageUser, setMessageUser] = useState(null);
  const [confirmBlock, setConfirmBlock] = useState(null);
  const [deletingUser, setDeletingUser] = useState(null);

  useEffect(() => {
    if (location.state) {
      if (location.state.status === 'blocked') setTab('BLOCKED');
      else if (location.state.role === 'WORKER' && location.state.status === 'unverified') {
        setTab('KYC_PENDING');
        setStatusFilter('');
      } else if (location.state.role !== undefined) setTab(location.state.role || 'ALL');
      if (location.state.search !== undefined) {
        setSearchInput(location.state.search || '');
        setSearch(location.state.search || '');
      }
      setPage(0);
    }
  }, [location.state]);

  useEffect(() => {
    api.get('/api/regions').then(setRegions).catch(() => {});
  }, []);

  useEffect(() => {
    const t = setTimeout(() => {
      setSearch(searchInput.trim());
      setPage(0);
    }, 300);
    return () => clearTimeout(t);
  }, [searchInput]);

  const loadStats = useCallback(() => {
    api.get('/api/admin/stats', { days: 30 }).then(setStats).catch(() => {});
  }, []);

  useEffect(() => {
    loadStats();
  }, [loadStats]);

  const load = useCallback(() => {
    setError(null);
    setLoading(true);
    const derivedRole =
      tab === 'WORKER' || tab === 'EMPLOYER' || tab === 'KYC_PENDING' ? (tab === 'KYC_PENDING' ? 'WORKER' : tab) : undefined;
    const derivedActive =
      tab === 'BLOCKED' ? false : statusFilter === 'active' ? true : statusFilter === 'blocked' ? false : undefined;
    const derivedVerified = statusFilter === 'unverified' ? false : undefined;
    const derivedKyc =
      tab === 'KYC_PENDING'
        ? false
        : kycFilter === 'verified'
          ? true
          : kycFilter === 'pending'
            ? false
            : undefined;

    api
      .get('/api/admin/users', {
        role: derivedRole,
        active: derivedActive,
        verified: derivedVerified,
        workerVerified: derivedKyc,
        regionId: regionId || undefined,
        search: search || undefined,
        page,
        size: pageSize,
        sort: 'id,desc',
      })
      .then((res) => {
        setData(res);
        setSelectedUser((cur) => {
          if (cur) {
            const refreshed = res.content.find((u) => u.id === cur.id);
            if (refreshed) return refreshed;
          }
          if (typeof window !== 'undefined' && window.innerWidth >= 1280 && !cur) {
            return res.content.find((u) => u.role !== 'ADMIN') || res.content[0] || null;
          }
          return cur;
        });
      })
      .catch((e) => setError(e instanceof ApiError ? e.message : "Yuklab bo'lmadi"))
      .finally(() => setLoading(false));
  }, [tab, statusFilter, kycFilter, regionId, search, page, pageSize]);

  useEffect(() => {
    load();
  }, [load]);

  function clearFilters() {
    setTab('ALL');
    setStatusFilter('');
    setKycFilter('');
    setRegionId('');
    setSearchInput('');
    setSearch('');
    setPage(0);
  }

  async function setActive(user, active) {
    setBusyId(user.id);
    try {
      await api.patch(`/api/admin/users/${user.id}/active`, { active });
      toast.success(active ? 'Foydalanuvchi faollashtirildi' : 'Foydalanuvchi bloklandi');
      load();
      loadStats();
    } catch (e) {
      toast.error(e instanceof ApiError ? e.message : "Amalni bajarib bo'lmadi");
    } finally {
      setBusyId(null);
    }
  }

  function toggleActive(user) {
    if (user.active) setConfirmBlock(user);
    else setActive(user, true);
  }

  async function toggleWorkerVerified(user) {
    setBusyId(user.id);
    try {
      await api.patch(`/api/admin/users/${user.id}/verified?verified=${!user.workerVerified}`);
      toast.success(user.workerVerified ? 'KYC tasdiq bekor qilindi' : 'Usta (KYC) tasdiqlandi');
      load();
      loadStats();
    } catch (e) {
      toast.error(e instanceof ApiError ? e.message : "Amalni bajarib bo'lmadi");
    } finally {
      setBusyId(null);
    }
  }

  function handleExportExcel() {
    if (!data?.content?.length) {
      toast.error("Eksport qilish uchun ma'lumot yo'q");
      return;
    }
    exportCsv(
      'ishchi-foydalanuvchilar.csv',
      ['ID', 'Ism-familiya', 'Rol', 'Telefon', 'Hudud', 'KYC', 'Holat', "Ro'yxat sanasi"],
      data.content.map((u) => [
        u.id,
        u.fullName || '',
        ROLE_LABELS[u.role] || u.role,
        u.phone,
        [u.regionName, u.districtName].filter(Boolean).join(', '),
        u.workerVerified ? 'Tasdiqlangan' : u.role === 'WORKER' ? 'Tekshiruvda' : '—',
        u.active ? 'Faol' : 'Bloklangan',
        formatShortDateUz(u.createdAt),
      ])
    );
    toast.success('Excel (CSV) fayl yuklab olindi');
  }

  const verifiedWorkers = Math.max(0, (stats?.totalWorkers || 0) - (stats?.unverifiedWorkers || 0));
  const verifiedPct =
    stats?.totalWorkers > 0 ? ((verifiedWorkers / stats.totalWorkers) * 100).toFixed(1) : '0.0';
  const hasFilters = tab !== 'ALL' || statusFilter || kycFilter || regionId || searchInput;

  return (
    <div className="space-y-4">
      <PageHeader
        title="Foydalanuvchilar"
        subtitle="Platforma foydalanuvchilarini boshqarish, tekshirish va nazorat qilish"
        actions={
          <button
            type="button"
            onClick={handleExportExcel}
            className="btn bg-surface border border-line text-text hover:bg-bg inline-flex items-center gap-1.5"
          >
            <Download size={15} /> Excel
          </button>
        }
      />

      {/* Top KPI Cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <KpiCard
          icon={Users}
          tone="blue"
          label="Jami foydalanuvchilar"
          value={stats ? fmt(stats.totalUsers) : '—'}
          active={tab === 'ALL'}
          onClick={() => {
            setTab('ALL');
            setPage(0);
          }}
          sub={
            stats && (
              <span className="text-emerald-600 dark:text-emerald-400">
                +{stats.usersGrowthPct}% · bugun +{stats.newUsersToday}
              </span>
            )
          }
        />
        <KpiCard
          icon={HardHat}
          tone="amber"
          label="Ustalar"
          value={stats ? fmt(stats.totalWorkers) : '—'}
          active={tab === 'WORKER'}
          onClick={() => {
            setTab('WORKER');
            setPage(0);
          }}
          sub={
            stats && (
              <span className="text-emerald-600 dark:text-emerald-400">
                +{stats.workersGrowthPct}% · faol {fmt(stats.activeWorkers)}
              </span>
            )
          }
        />
        <KpiCard
          icon={Briefcase}
          tone="indigo"
          label="Ish beruvchilar"
          value={stats ? fmt(stats.totalEmployers) : '—'}
          active={tab === 'EMPLOYER'}
          onClick={() => {
            setTab('EMPLOYER');
            setPage(0);
          }}
          sub={<span className="text-text-secondary">Buyurtma joylovchilar</span>}
        />
        <KpiCard
          icon={ShieldCheck}
          tone="emerald"
          label="Tasdiqlangan (KYC)"
          value={stats ? fmt(verifiedWorkers) : '—'}
          active={kycFilter === 'verified'}
          onClick={() => {
            setTab('WORKER');
            setKycFilter((v) => (v === 'verified' ? '' : 'verified'));
            setPage(0);
          }}
          sub={
            <span className="text-emerald-600 dark:text-emerald-400">
              {verifiedPct}% tasdiqlangan
            </span>
          }
        />
      </div>

      {/* Main Split Workspace: Table + Right Inspector */}
      <div className="flex items-start gap-4">
        <div className="flex-1 min-w-0 space-y-3">
          {/* Tabs + Filters */}
          <div className="flex flex-wrap items-center justify-between gap-2.5">
            <PillTabs
              value={tab}
              onChange={(val) => {
                setTab(val);
                setPage(0);
              }}
              tabs={[
                { value: 'ALL', label: 'Barchasi', count: stats?.totalUsers },
                { value: 'WORKER', label: 'Ustalar', count: stats?.totalWorkers },
                { value: 'EMPLOYER', label: 'Ish beruvchilar', count: stats?.totalEmployers },
                { value: 'KYC_PENDING', label: 'KYC kutilmoqda', count: stats?.unverifiedWorkers },
                { value: 'BLOCKED', label: 'Bloklangan', count: stats?.blockedUsers },
              ]}
            />
          </div>

          <div className="card !p-0 overflow-hidden">
            {/* Compact Filter Toolbar */}
            <div className="flex flex-wrap items-center gap-2 p-3 border-b border-line bg-bg/40">
              <div className="relative flex-1 min-w-[200px]">
                <Search size={15} className="absolute left-3 top-1/2 -translate-y-1/2 text-text-secondary" />
                <input
                  type="text"
                  className="input w-full !pl-9 !py-1.5 text-[13px]"
                  placeholder="Ism, telefon raqam yoki ID..."
                  value={searchInput}
                  onChange={(e) => setSearchInput(e.target.value)}
                />
              </div>

              <select
                className="select !py-1.5 text-[12.5px] max-w-full"
                value={regionId}
                onChange={(e) => {
                  setRegionId(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Viloyat (barchasi)</option>
                {regions.map((r) => (
                  <option key={r.id} value={r.id}>
                    {r.name}
                  </option>
                ))}
              </select>

              <select
                className="select !py-1.5 text-[12.5px]"
                value={statusFilter}
                onChange={(e) => {
                  setStatusFilter(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Holat</option>
                <option value="active">Faol</option>
                <option value="blocked">Bloklangan</option>
                <option value="unverified">Telefon tasdiqlanmagan</option>
              </select>

              <select
                className="select !py-1.5 text-[12.5px]"
                value={kycFilter}
                onChange={(e) => {
                  setKycFilter(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Tasdiqlash (KYC)</option>
                <option value="verified">Tasdiqlangan</option>
                <option value="pending">Tekshiruvda</option>
              </select>

              {hasFilters && (
                <button
                  type="button"
                  onClick={clearFilters}
                  className="btn bg-surface border border-line text-primary hover:bg-bg inline-flex items-center gap-1 !py-1.5 text-[12.5px]"
                >
                  <FilterX size={14} /> Filtrlarni tozalash
                </button>
              )}
            </div>

            {error && <div className="error-text !m-3.5">{error}</div>}

            {/* Desktop Table */}
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full border-collapse text-[13px]">
                <thead>
                  <tr className="bg-bg/50 border-b border-line">
                    <th className="py-2.5 px-3 text-left text-[11px] font-bold text-text-secondary">Foydalanuvchi</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Rol</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Telefon</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Hudud</th>
                    <th className="py-2.5 px-2 text-center text-[11px] font-bold text-text-secondary">KYC</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Holat</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Ro&apos;yxat sanasi</th>
                    <th className="py-2.5 px-2 text-right text-[11px] font-bold text-text-secondary">Amallar</th>
                  </tr>
                </thead>
                <tbody className={loading ? 'opacity-60' : ''}>
                  {data?.content?.map((u) => {
                    const isSelected = selectedUser?.id === u.id;
                    return (
                      <tr
                        key={u.id}
                        onClick={() => u.role !== 'ADMIN' && setSelectedUser(u)}
                        className={[
                          'border-b border-line last:border-b-0 transition-colors',
                          u.role !== 'ADMIN' ? 'cursor-pointer hover:bg-primary/[0.04]' : '',
                          isSelected ? 'bg-primary/[0.07]' : '',
                        ].join(' ')}
                      >
                        <td className="py-2.5 px-3">
                          <div className="flex items-center gap-2.5 min-w-0">
                            <Avatar user={u} size={36} />
                            <div className="min-w-0">
                              <div className="font-bold text-text truncate max-w-[180px]">
                                {u.fullName || 'Ism kiritilmagan'}
                              </div>
                              <div className="text-[11px] text-text-secondary tabular-nums">ID: #{u.id}</div>
                            </div>
                          </div>
                        </td>
                        <td className="py-2.5 px-2.5">
                          <span
                            className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-bold ${
                              ROLE_PILL[u.role] || ROLE_PILL.WORKER
                            }`}
                          >
                            {u.role === 'WORKER' ? <HardHat size={11} /> : <Briefcase size={11} />}
                            {ROLE_LABELS[u.role] || u.role}
                          </span>
                        </td>
                        <td className="py-2.5 px-2.5 whitespace-nowrap">
                          <span className="inline-flex items-center gap-1 font-medium tabular-nums text-text">
                            {u.phone}
                            <CopyPhone phone={u.phone} />
                          </span>
                        </td>
                        <td className="py-2.5 px-2.5 text-text-secondary max-w-[130px] truncate">
                          {u.regionName || '—'}
                        </td>
                        <td className="py-2.5 px-2 text-center">
                          {u.workerVerified ? (
                            <span title="Tasdiqlangan" className="inline-flex text-emerald-600">
                              <CheckCircle2 size={17} />
                            </span>
                          ) : u.role === 'WORKER' ? (
                            <span title="Tekshiruvda" className="inline-flex text-amber-500">
                              <Clock size={17} />
                            </span>
                          ) : (
                            <span className="text-text-secondary">—</span>
                          )}
                        </td>
                        <td className="py-2.5 px-2.5">
                          <span
                            className={`inline-flex items-center gap-1.5 px-2 py-0.5 rounded-full text-[11px] font-bold ${
                              u.active
                                ? 'bg-emerald-500/12 text-emerald-600 dark:text-emerald-400'
                                : 'bg-rose-500/12 text-rose-600 dark:text-rose-400'
                            }`}
                          >
                            <span className={`w-1.5 h-1.5 rounded-full ${u.active ? 'bg-emerald-500' : 'bg-rose-500'}`} />
                            {u.active ? 'Faol' : 'Bloklangan'}
                          </span>
                        </td>
                        <td className="py-2.5 px-2.5 text-text-secondary whitespace-nowrap tabular-nums">
                          {formatShortDateUz(u.createdAt)}
                        </td>
                        <td className="py-2.5 px-2 text-right">
                          <RowMenu
                            user={u}
                            walletEnabled={walletEnabled}
                            busy={busyId === u.id}
                            onToggleActive={toggleActive}
                            onToggleVerified={toggleWorkerVerified}
                            onWallet={setWalletUser}
                            onMessage={setMessageUser}
                            onDelete={setDeletingUser}
                          />
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile Card List (< 768px) */}
            <div className="md:hidden divide-y divide-line">
              {data?.content?.map((u) => (
                <div
                  key={u.id}
                  onClick={() => u.role !== 'ADMIN' && setSelectedUser(u)}
                  className="p-3.5 flex items-center justify-between gap-3 cursor-pointer hover:bg-bg/60"
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <Avatar user={u} size={40} />
                    <div className="min-w-0">
                      <div className="font-bold text-[13.5px] text-text truncate">
                        {u.fullName || u.phone} <span className="text-[11px] text-text-secondary font-normal">#{u.id}</span>
                      </div>
                      <div className="text-[12px] text-text-secondary tabular-nums truncate">
                        {u.phone} {u.regionName ? `· ${u.regionName}` : ''}
                      </div>
                      <div className="flex items-center gap-1.5 mt-1">
                        <span className={`px-2 py-0.5 rounded-full text-[10.5px] font-bold ${ROLE_PILL[u.role]}`}>
                          {ROLE_LABELS[u.role] || u.role}
                        </span>
                        <span
                          className={`px-2 py-0.5 rounded-full text-[10.5px] font-bold ${
                            u.active ? 'bg-emerald-500/12 text-emerald-600' : 'bg-rose-500/12 text-rose-600'
                          }`}
                        >
                          {u.active ? 'Faol' : 'Bloklangan'}
                        </span>
                      </div>
                    </div>
                  </div>
                  <RowMenu
                    user={u}
                    walletEnabled={walletEnabled}
                    busy={busyId === u.id}
                    onToggleActive={toggleActive}
                    onToggleVerified={toggleWorkerVerified}
                    onWallet={setWalletUser}
                    onMessage={setMessageUser}
                    onDelete={setDeletingUser}
                  />
                </div>
              ))}
            </div>

            {data && data.content.length === 0 && !loading && (
              <div className="empty-state">Mos foydalanuvchi topilmadi</div>
            )}

            <DataPagination
              page={page}
              pageSize={pageSize}
              totalElements={data?.totalElements ?? 0}
              totalPages={data?.totalPages ?? 1}
              onPageChange={setPage}
              onPageSizeChange={(s) => {
                setPageSize(s);
                setPage(0);
              }}
            />
          </div>
        </div>

        {/* Right Split Inspector */}
        <InspectorPanel
          open={Boolean(selectedUser)}
          onClose={() => setSelectedUser(null)}
          title={selectedUser?.fullName || selectedUser?.phone}
        >
          {selectedUser && (
            <UserInspector
              user={selectedUser}
              busy={busyId === selectedUser.id}
              walletEnabled={walletEnabled}
              onClose={() => setSelectedUser(null)}
              onToggleActive={toggleActive}
              onToggleVerified={toggleWorkerVerified}
              onWallet={setWalletUser}
              onMessage={setMessageUser}
              onDelete={setDeletingUser}
            />
          )}
        </InspectorPanel>
      </div>

      {/* Confirmation & Action Modals */}
      {confirmBlock && (
        <Modal title="Foydalanuvchini bloklash" onClose={() => setConfirmBlock(null)}>
          <p className="mt-0 mb-5 text-[14px]">
            <strong>{confirmBlock.fullName || confirmBlock.phone}</strong> bloklangach ilovadan foydalana olmaydi. Davom etasizmi?
          </p>
          <div className="modal-actions">
            <button type="button" className="btn btn-outline" onClick={() => setConfirmBlock(null)}>
              Bekor qilish
            </button>
            <button
              type="button"
              className="btn bg-danger text-white"
              onClick={() => {
                const target = confirmBlock;
                setConfirmBlock(null);
                setActive(target, false);
              }}
            >
              Bloklash
            </button>
          </div>
        </Modal>
      )}

      {deletingUser && (
        <DeleteUserModal
          user={deletingUser}
          walletEnabled={walletEnabled}
          onClose={() => setDeletingUser(null)}
          onDeleted={() => {
            const gone = deletingUser;
            setDeletingUser(null);
            setSelectedUser((cur) => (cur && cur.id === gone.id ? null : cur));
            if (data && data.content.length === 1 && page > 0) setPage((p) => p - 1);
            else load();
            loadStats();
          }}
        />
      )}

      {walletUser && <WalletModal user={walletUser} onClose={() => setWalletUser(null)} />}
      {messageUser && <SendMessageModal user={messageUser} onClose={() => setMessageUser(null)} />}
    </div>
  );
}

function UserInspector({
  user,
  busy,
  onClose,
  onToggleActive,
  onToggleVerified,
  onWallet,
  onMessage,
  onDelete,
}) {
  const navigate = useNavigate();
  const [tab, setTab] = useState('asosiy'); // asosiy | buyurtmalar | moliya | faollik
  const [profile, setProfile] = useState(null);
  const [summary, setSummary] = useState(null);
  const [error, setError] = useState(null);

  useEffect(() => {
    setProfile(null);
    setSummary(null);
    setError(null);
    Promise.all([
      api.get(`/api/admin/users/${user.id}/profile`).catch((e) => {
        setError(e instanceof ApiError ? e.message : "Profilni yuklab bo'lmadi");
        return null;
      }),
      api.get(`/api/admin/users/${user.id}/summary`).catch(() => null),
    ]).then(([p, s]) => {
      setProfile(p);
      setSummary(s);
    });
  }, [user.id]);

  const orderMetric = user.role === 'WORKER' ? (summary?.applicationsCount ?? 0) : (summary?.jobsCount ?? 0);

  return (
    <div className="flex flex-col">
      {/* Top Bar */}
      <div className="flex items-center justify-between px-4 pt-3.5 pb-2">
        <span className="text-[11.5px] font-bold uppercase tracking-wider text-text-secondary">
          Profil tafsilotlari
        </span>
        <button
          type="button"
          onClick={onClose}
          aria-label="Yopish"
          className="w-7 h-7 rounded-lg bg-bg border-0 text-text-secondary hover:text-text cursor-pointer grid place-items-center"
        >
          <X size={15} />
        </button>
      </div>

      {/* User Identity */}
      <div className="px-4 pb-3 flex items-center gap-3">
        <Avatar user={{ ...user, avatarUrl: profile?.avatarUrl ?? user.avatarUrl }} size={54} />
        <div className="min-w-0 flex-1">
          <div className="flex items-center gap-1.5">
            <span className="font-extrabold text-[15.5px] text-text truncate">
              {user.fullName || 'Ism kiritilmagan'}
            </span>
            {user.workerVerified && <BadgeCheck size={16} className="text-[#2563EB] shrink-0" />}
          </div>
          <div className="text-[12px] text-text-secondary tabular-nums">ID: #{user.id}</div>
          <div className="flex flex-wrap items-center gap-1.5 mt-1.5">
            <span className={`px-2 py-0.5 rounded-full text-[10.5px] font-bold ${ROLE_PILL[user.role]}`}>
              {ROLE_LABELS[user.role] || user.role}
            </span>
            <span
              className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10.5px] font-bold ${
                user.active ? 'bg-emerald-500/12 text-emerald-600' : 'bg-rose-500/12 text-rose-600'
              }`}
            >
              <span className={`w-1.5 h-1.5 rounded-full ${user.active ? 'bg-emerald-500' : 'bg-rose-500'}`} />
              {user.active ? 'Faol' : 'Bloklangan'}
            </span>
          </div>
        </div>
      </div>

      {/* Inspector Tabs */}
      <div className="flex border-b border-line px-4 gap-4 overflow-x-auto">
        {[
          { key: 'asosiy', label: 'Asosiy' },
          { key: 'buyurtmalar', label: 'Buyurtmalar' },
          { key: 'moliya', label: 'Moliya' },
          { key: 'faollik', label: 'Faollik' },
        ].map((t) => (
          <button
            key={t.key}
            type="button"
            onClick={() => setTab(t.key)}
            className={[
              'py-2 text-[12.5px] font-bold bg-transparent border-0 border-b-2 cursor-pointer whitespace-nowrap font-sans transition-colors',
              tab === t.key
                ? 'border-[#2563EB] text-[#2563EB]'
                : 'border-transparent text-text-secondary hover:text-text',
            ].join(' ')}
          >
            {t.label}
          </button>
        ))}
      </div>

      {error && <div className="error-text !m-4">{error}</div>}

      <div className="p-4 space-y-3.5">
        {tab === 'asosiy' && (
          <>
            <div className="space-y-2.5 text-[13px]">
              <div className="flex items-center justify-between gap-2">
                <span className="flex items-center gap-2 text-text font-semibold tabular-nums">
                  <Phone size={14} className="text-text-secondary" />
                  {user.phone}
                </span>
                <CopyPhone phone={user.phone} />
              </div>
              <div className="flex items-center gap-2 text-text-secondary">
                <MapPin size={14} className="shrink-0" />
                <span className="truncate">
                  {[profile?.regionName || user.regionName, profile?.districtName || user.districtName]
                    .filter(Boolean)
                    .join(', ') || 'Hudud kiritilmagan'}
                </span>
              </div>
              <div className="flex items-center gap-2 text-text-secondary">
                <Calendar size={14} className="shrink-0" />
                <span>Ro&apos;yxatdan o&apos;tgan: {formatShortDateUz(user.createdAt)}</span>
              </div>
            </div>

            {user.role === 'WORKER' && (
              <button
                type="button"
                disabled={busy}
                onClick={() => onToggleVerified(user)}
                className={[
                  'w-full px-3 py-2.5 rounded-xl border flex items-center justify-between gap-2 cursor-pointer text-left font-sans transition-colors',
                  user.workerVerified
                    ? 'bg-emerald-500/10 border-emerald-500/25 text-emerald-700 dark:text-emerald-300'
                    : 'bg-amber-500/10 border-amber-500/25 text-amber-700 dark:text-amber-300',
                ].join(' ')}
              >
                <span className="flex items-center gap-2 text-[12.5px] font-bold">
                  {user.workerVerified ? <CheckCircle2 size={16} /> : <Clock size={16} />}
                  {user.workerVerified ? 'KYC tasdiqlangan' : 'KYC tasdiqlanmagan (bosib tasdiqlang)'}
                </span>
                <span className="text-[11px] font-semibold opacity-80">{formatShortDateUz(user.createdAt)}</span>
              </button>
            )}

            {/* 4 Mini Stats */}
            <div className="grid grid-cols-2 sm:grid-cols-4 xl:grid-cols-2 gap-2">
              <div className="rounded-xl bg-bg border border-line/80 p-2.5 text-center">
                <Briefcase size={15} className="mx-auto text-[#2563EB] mb-1" />
                <div className="text-[15px] font-extrabold text-text tabular-nums">{fmt(orderMetric)}</div>
                <div className="text-[11px] text-text-secondary">
                  {user.role === 'WORKER' ? 'Arizalar' : 'Buyurtma'}
                </div>
              </div>
              <div className="rounded-xl bg-bg border border-line/80 p-2.5 text-center">
                <Star size={15} className="mx-auto text-amber-500 mb-1" />
                <div className="text-[15px] font-extrabold text-text tabular-nums">
                  {user.ratingAverage ? user.ratingAverage.toFixed(1) : '—'}
                </div>
                <div className="text-[11px] text-text-secondary">Reyting</div>
              </div>
              <div className="rounded-xl bg-bg border border-line/80 p-2.5 text-center">
                <Star size={15} fill="currentColor" className="mx-auto text-amber-400 mb-1" />
                <div className="text-[15px] font-extrabold text-text tabular-nums">
                  {fmt(summary?.starsBalance ?? 0)}
                </div>
                <div className="text-[11px] text-text-secondary">Yulduz</div>
              </div>
              <div className="rounded-xl bg-bg border border-line/80 p-2.5 text-center">
                <Wallet size={15} className="mx-auto text-emerald-600 mb-1" />
                <div className="text-[13.5px] font-extrabold text-text tabular-nums truncate">
                  {fmt(summary?.walletBalance ?? 0)}
                </div>
                <div className="text-[11px] text-text-secondary">Balans (so&apos;m)</div>
              </div>
            </div>
          </>
        )}

        {tab === 'buyurtmalar' && (
          <div className="space-y-2">
            {!summary && <div className="text-[12.5px] text-text-secondary">Yuklanmoqda...</div>}
            {summary && (!summary.recentJobs || summary.recentJobs.length === 0) && (
              <div className="text-center py-6 text-[12.5px] text-text-secondary">
                Hozircha buyurtma yoki ariza tarixi yo&apos;q
              </div>
            )}
            {summary?.recentJobs?.map((j) => (
              <button
                key={j.id}
                type="button"
                onClick={() => navigate('/jobs', { state: { search: j.title } })}
                className="w-full p-2.5 rounded-xl bg-bg border border-line/80 hover:border-primary/40 text-left cursor-pointer font-sans"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[12.5px] font-bold text-text truncate">
                    #{j.id} · {j.title}
                  </span>
                  <span className="badge badge-neutral shrink-0 text-[10.5px]">{j.status}</span>
                </div>
                <div className="text-[11.5px] text-text-secondary mt-1">
                  {j.regionName} · {fmt(j.payment)} so&apos;m
                </div>
              </button>
            ))}
          </div>
        )}

        {tab === 'moliya' && (
          <div className="space-y-3">
            <div className="rounded-xl bg-bg border border-line p-3 flex items-center justify-between">
              <div>
                <div className="text-[11.5px] text-text-secondary">Pul balansi</div>
                <div className="text-[18px] font-extrabold text-text tabular-nums">
                  {fmt(summary?.walletBalance ?? 0)} so&apos;m
                </div>
              </div>
              <Wallet size={20} className="text-emerald-600" />
            </div>
            <div className="rounded-xl bg-bg border border-line p-3 flex items-center justify-between">
              <div>
                <div className="text-[11.5px] text-text-secondary">Yulduzcha balansi</div>
                <div className="text-[18px] font-extrabold text-text tabular-nums">
                  {fmt(summary?.starsBalance ?? 0)} ★
                </div>
              </div>
              <Star size={20} className="text-amber-500" />
            </div>
            <button
              type="button"
              onClick={() => onWallet(user)}
              className="btn btn-primary w-full"
            >
              Balansni boshqarish
            </button>
          </div>
        )}

        {tab === 'faollik' && (
          <div className="space-y-2 text-[12.5px]">
            <div className="flex justify-between py-1.5 border-b border-line">
              <span className="text-text-secondary">Telefon tasdiqlangan (OTP)</span>
              <strong className={user.verified ? 'text-emerald-600' : 'text-amber-600'}>
                {user.verified ? 'Ha' : "Yo'q"}
              </strong>
            </div>
            <div className="flex justify-between py-1.5 border-b border-line">
              <span className="text-text-secondary">Telegram ulangan</span>
              <strong>{user.telegramLinked ? 'Ha' : "Yo'q"}</strong>
            </div>
            {profile?.role === 'WORKER' && (
              <>
                <div className="flex justify-between py-1.5 border-b border-line">
                  <span className="text-text-secondary">Ish holati</span>
                  <strong>{profile.available ? "Bo'sh (ish qidirmoqda)" : 'Band'}</strong>
                </div>
                <div className="flex justify-between py-1.5 border-b border-line">
                  <span className="text-text-secondary">Tajriba</span>
                  <strong>{profile.experienceYears != null ? `${profile.experienceYears} yil` : '—'}</strong>
                </div>
                <div className="flex justify-between py-1.5 border-b border-line">
                  <span className="text-text-secondary">Ish turi</span>
                  <strong>{WORK_PREF_LABELS[profile.workPreference] || '—'}</strong>
                </div>
              </>
            )}
            <div className="flex justify-between py-1.5">
              <span className="text-text-secondary">Qo&apos;shilgan</span>
              <strong>{formatDateTimeUz(user.createdAt)}</strong>
            </div>
          </div>
        )}

        {/* Action Buttons Stack matching mockup */}
        <div className="pt-2 space-y-2 border-t border-line">
          {user.telegramLinked && (
            <button
              type="button"
              onClick={() => onMessage(user)}
              className="w-full py-2.5 px-3 rounded-xl border border-[#DBEAFE] bg-[#EFF6FF] hover:bg-[#DBEAFE]/70 text-[#1D4ED8] font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-2 font-sans"
            >
              <MessageSquare size={15} /> Xabar yozish
            </button>
          )}
          <div className="grid grid-cols-2 gap-2">
            <button
              type="button"
              disabled={busy}
              onClick={() => onToggleActive(user)}
              className={`py-2 px-3 rounded-xl border font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans ${
                user.active
                  ? 'border-rose-200 bg-rose-50 hover:bg-rose-100 text-rose-600'
                  : 'border-emerald-200 bg-emerald-50 hover:bg-emerald-100 text-emerald-700'
              }`}
            >
              {user.active ? <Ban size={14} /> : <Check size={14} />}
              {user.active ? 'Bloklash' : 'Faollashtirish'}
            </button>
            <button
              type="button"
              disabled={busy}
              onClick={() => onDelete(user)}
              className="py-2 px-3 rounded-xl border border-line bg-bg hover:bg-rose-50 hover:border-rose-200 text-text-secondary hover:text-rose-600 font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans"
            >
              <Trash2 size={14} /> O&apos;chirish
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}

function DeleteUserModal({ user, walletEnabled, onClose, onDeleted }) {
  const toast = useToast();
  const [confirmText, setConfirmText] = useState('');
  const [balance, setBalance] = useState(null);
  const [error, setError] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!walletEnabled) return;
    api
      .get(`/api/admin/wallets/${user.id}`)
      .then((w) => setBalance(Number(w.balance)))
      .catch(() => setBalance(null));
  }, [user.id, walletEnabled]);

  const confirmed = confirmText.trim() === user.phone;

  async function remove(e) {
    e.preventDefault();
    if (!confirmed || busy) return;
    setBusy(true);
    setError(null);
    try {
      await api.del(`/api/admin/users/${user.id}`);
      toast.success("Foydalanuvchi o'chirildi");
      onDeleted();
    } catch (err) {
      setError(err instanceof ApiError ? err.message : "O'chirib bo'lmadi");
      setBusy(false);
    }
  }

  return (
    <Modal title="Foydalanuvchini o'chirish" onClose={busy ? () => {} : onClose}>
      <p className="mt-0 mb-3 text-[14px]">
        <strong>{user.fullName || user.phone}</strong> akkaunti butunlay o&apos;chiriladi. Bu amalni qaytarib bo&apos;lmaydi.
      </p>
      {walletEnabled && balance > 0 && (
        <div className="error-text">Diqqat: hamyonda {balance.toLocaleString('uz-UZ')} so&apos;m qoldiq bor.</div>
      )}
      <form onSubmit={remove}>
        <div className="field">
          <label>
            Tasdiqlash uchun telefon raqamini kiriting: <strong>{user.phone}</strong>
          </label>
          <input
            type="text"
            value={confirmText}
            onChange={(e) => setConfirmText(e.target.value)}
            placeholder={user.phone}
            autoComplete="off"
          />
        </div>
        {error && <div className="error-text">{error}</div>}
        <div className="modal-actions">
          <button type="button" className="btn btn-outline" onClick={onClose} disabled={busy}>
            Bekor qilish
          </button>
          <button type="submit" className="btn bg-danger text-white" disabled={!confirmed || busy}>
            {busy ? "O'chirilmoqda..." : "Butunlay o'chirish"}
          </button>
        </div>
      </form>
    </Modal>
  );
}

function SendMessageModal({ user, onClose }) {
  const [text, setText] = useState('');
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [sending, setSending] = useState(false);

  async function send(e) {
    e.preventDefault();
    if (!text.trim()) return;
    setSending(true);
    setError(null);
    setSuccess(null);
    try {
      await api.post(`/api/admin/users/${user.id}/telegram-message`, { text: text.trim() });
      setSuccess('Xabar yuborildi');
      setText('');
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Yuborib bo'lmadi");
    } finally {
      setSending(false);
    }
  }

  return (
    <Modal title={`Telegram xabar — ${user.fullName || user.phone}`} onClose={onClose}>
      <form onSubmit={send}>
        <div className="field">
          <label>Xabar matni</label>
          <textarea value={text} onChange={(e) => setText(e.target.value)} rows={4} placeholder="Xabar yozing..." />
        </div>
        {error && <div className="error-text">{error}</div>}
        {success && <div className="text-emerald-600 text-[13px] mb-3">{success}</div>}
        <div className="modal-actions">
          <button type="button" className="btn btn-outline" onClick={onClose}>
            Yopish
          </button>
          <button type="submit" className="btn btn-primary" disabled={sending || !text.trim()}>
            {sending ? 'Yuborilmoqda...' : 'Yuborish'}
          </button>
        </div>
      </form>
    </Modal>
  );
}

function WalletModal({ user, onClose }) {
  const [wallet, setWallet] = useState(null);
  const [amount, setAmount] = useState('');
  const [starAmount, setStarAmount] = useState('');
  const [note, setNote] = useState('');
  const [error, setError] = useState(null);
  const [busy, setBusy] = useState(false);

  const load = useCallback(() => {
    api
      .get(`/api/admin/wallets/${user.id}`)
      .then(setWallet)
      .catch((e) => setError(e instanceof ApiError ? e.message : "Hamyonni yuklab bo'lmadi"));
  }, [user.id]);

  useEffect(() => {
    load();
  }, [load]);

  async function submitMoney(e) {
    e.preventDefault();
    const parsed = Number(amount);
    if (!parsed) return setError("To'g'ri summa kiriting");
    setBusy(true);
    setError(null);
    try {
      await api.post(`/api/admin/wallets/${user.id}/adjust`, { amount: parsed, note: note || null });
      setAmount('');
      setNote('');
      load();
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Amalni bajarib bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  async function submitStars(e) {
    e.preventDefault();
    const parsed = Number(starAmount);
    if (!parsed) return setError("To'g'ri yulduzcha sonini kiriting");
    setBusy(true);
    setError(null);
    try {
      await api.post(`/api/admin/wallets/${user.id}/adjust-stars`, { amount: parsed, note: note || null });
      setStarAmount('');
      setNote('');
      load();
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Amalni bajarib bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal title={`Hamyon — ${user.fullName || user.phone}`} onClose={onClose}>
      {wallet && (
        <div className="grid grid-cols-2 gap-3 mb-4">
          <div className="p-3 rounded-xl bg-bg border border-line">
            <div className="text-[11px] text-text-secondary">Pul balansi</div>
            <div className="text-[18px] font-extrabold text-primary">{fmt(wallet.balance)} so&apos;m</div>
          </div>
          <div className="p-3 rounded-xl bg-bg border border-line">
            <div className="text-[11px] text-text-secondary">Yulduzcha</div>
            <div className="text-[18px] font-extrabold text-amber-500">{fmt(wallet.starsBalance)} ★</div>
          </div>
        </div>
      )}
      <form onSubmit={submitMoney} className="space-y-2 mb-4">
        <div className="field !mb-2">
          <label>Pul summasi (musbat — qo&apos;shish, manfiy — ayirish)</label>
          <input type="number" value={amount} onChange={(e) => setAmount(e.target.value)} placeholder="50000" />
        </div>
        <div className="field !mb-2">
          <label>Izoh</label>
          <input type="text" value={note} onChange={(e) => setNote(e.target.value)} placeholder="Sabab (ixtiyoriy)" />
        </div>
        <button type="submit" className="btn btn-primary w-full" disabled={busy}>
          Pul balansiga qo&apos;llash
        </button>
      </form>
      <form onSubmit={submitStars} className="pt-3 border-t border-line space-y-2">
        <div className="field !mb-2">
          <label>Yulduzcha qo&apos;shish / ayirish</label>
          <input type="number" value={starAmount} onChange={(e) => setStarAmount(e.target.value)} placeholder="50" />
        </div>
        {error && <div className="error-text">{error}</div>}
        <div className="modal-actions">
          <button type="button" className="btn btn-outline" onClick={onClose}>
            Yopish
          </button>
          <button type="submit" className="btn btn-primary" disabled={busy}>
            Yulduzchaga qo&apos;llash
          </button>
        </div>
      </form>
    </Modal>
  );
}
