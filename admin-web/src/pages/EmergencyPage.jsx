import { useCallback, useEffect, useMemo, useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import {
  Award,
  BadgeCheck,
  Check,
  CheckCircle2,
  Clock,
  Copy,
  Download,
  ExternalLink,
  FilterX,
  HardHat,
  LayoutGrid,
  List,
  MapPin,
  Phone,
  RefreshCw,
  Search,
  Send,
  ShieldCheck,
  Star,
  User,
  Wrench,
  X,
  XCircle,
  Zap,
} from 'lucide-react';
import { api, ApiError, getAccessToken } from '../api/client.js';
import Modal from '../components/Modal.jsx';
import { useToast } from '../components/Toast.jsx';
import {
  DataPagination,
  formatDateTimeUz,
  formatShortDateUz,
  GrowthDelta,
  InspectorPanel,
  KpiCard,
  LightboxModal,
  PageHeader,
  PillTabs,
} from '../components/AdminUI.jsx';
import { exportCsv } from '../utils/exportCsv.js';

const STATUS_META = {
  APPROVED: {
    label: 'Tasdiqlangan',
    pill: 'bg-emerald-500/12 text-emerald-600 dark:text-emerald-400',
    dot: 'bg-emerald-500',
  },
  PENDING: {
    label: 'Tekshirilmoqda',
    pill: 'bg-amber-500/12 text-amber-600 dark:text-amber-400',
    dot: 'bg-amber-500',
  },
  REJECTED: {
    label: 'Rad etilgan',
    pill: 'bg-rose-500/12 text-rose-600 dark:text-rose-400',
    dot: 'bg-rose-500',
  },
};

const fmt = (n) => Number(n ?? 0).toLocaleString('uz-UZ');

function initialsOf(name) {
  const parts = (name || '').trim().split(/\s+/).filter(Boolean);
  if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase();
  return (name || 'U').slice(0, 2).toUpperCase();
}

const VALID_TABS = new Set(['WORKERS', 'KYC_PENDING', 'KYC_ALL', 'ALL', 'PENDING', 'APPROVED', 'REJECTED']);

export default function EmergencyPage() {
  const toast = useToast();
  const [searchParams, setSearchParams] = useSearchParams();
  const initialTab = searchParams.get('tab');
  const [stats, setStats] = useState({ pendingCount: 0, approvedCount: 0, rejectedCount: 0, totalSpecialists: 0 });
  const [kycStats, setKycStats] = useState({ pendingCount: 0, approvedCount: 0, rejectedCount: 0, totalCount: 0 });
  const [globalStats, setGlobalStats] = useState(null);
  const [applications, setApplications] = useState([]);
  const [knownCategories, setKnownCategories] = useState([]);
  const [kycSubmissions, setKycSubmissions] = useState([]);
  const [workers, setWorkers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState(VALID_TABS.has(initialTab) ? initialTab : 'WORKERS'); // WORKERS | KYC_PENDING | KYC_ALL | ALL | PENDING | APPROVED | REJECTED
  const [kycSubStatus, setKycSubStatus] = useState(''); // '' | PENDING | APPROVED | REJECTED
  const [categoryFilter, setCategoryFilter] = useState('');
  const [searchQuery, setSearchQuery] = useState('');
  const [debouncedSearch, setDebouncedSearch] = useState('');
  const [viewMode, setViewMode] = useState('list'); // list | grid
  const [page, setPage] = useState(0);
  const [pageSize, setPageSize] = useState(10);
  const [totalPages, setTotalPages] = useState(1);
  const [totalElements, setTotalElements] = useState(0);

  const [selectedApp, setSelectedApp] = useState(null);
  const [selectedWorker, setSelectedWorker] = useState(null);
  const [selectedKyc, setSelectedKyc] = useState(null);
  const [rejectModalApp, setRejectModalApp] = useState(null);
  const [rejectModalKyc, setRejectModalKyc] = useState(null);
  const [rejectionReason, setRejectionReason] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [previewPhoto, setPreviewPhoto] = useState(null);

  const isKycMode = statusFilter === 'KYC_PENDING' || statusFilter === 'KYC_ALL';

  useEffect(() => {
    const paramTab = searchParams.get('tab');
    if (paramTab && VALID_TABS.has(paramTab)) {
      setStatusFilter(paramTab);
      setPage(0);
    }
  }, [searchParams]);

  useEffect(() => {
    const t = setTimeout(() => {
      setDebouncedSearch(searchQuery.trim());
      setPage(0);
    }, 300);
    return () => clearTimeout(t);
  }, [searchQuery]);

  const fetchStats = useCallback(async () => {
    try {
      const [em, gl, ky] = await Promise.all([
        api.get('/api/admin/emergency/stats').catch(() => null),
        api.get('/api/admin/stats', { days: 30 }).catch(() => null),
        api.get('/api/admin/kyc/stats').catch(() => null),
      ]);
      if (em) setStats(em);
      if (gl) setGlobalStats(gl);
      if (ky) setKycStats(ky);
    } catch {
      // keep existing
    }
  }, []);

  const fetchList = useCallback(async () => {
    setLoading(true);
    try {
      if (statusFilter === 'KYC_PENDING' || statusFilter === 'KYC_ALL') {
        const effectiveStatus = statusFilter === 'KYC_PENDING' ? 'PENDING' : kycSubStatus || undefined;
        const data = await api.get('/api/admin/kyc/submissions', {
          status: effectiveStatus,
          search: debouncedSearch || undefined,
          page,
          size: pageSize,
        });
        const list = data?.content || [];
        setKycSubmissions(list);
        setTotalPages(data?.totalPages || 1);
        setTotalElements(data?.totalElements ?? list.length);
        setSelectedApp(null);
        setSelectedWorker(null);
        setSelectedKyc((cur) => {
          if (cur) {
            const refreshed = list.find((item) => item.id === cur.id);
            if (refreshed) return refreshed;
          }
          if (typeof window !== 'undefined' && window.innerWidth >= 1280 && !cur) {
            return list[0] || null;
          }
          return cur;
        });
      } else if (statusFilter === 'WORKERS') {
        const data = await api.get('/api/admin/users', {
          role: 'WORKER',
          search: debouncedSearch || undefined,
          page,
          size: pageSize,
          sort: 'id,desc',
        });
        const list = data?.content || [];
        setWorkers(list);
        setTotalPages(data?.totalPages || 1);
        setTotalElements(data?.totalElements ?? list.length);
        setSelectedApp(null);
        setSelectedKyc(null);
        setSelectedWorker((cur) => {
          if (cur) {
            const refreshed = list.find((w) => w.id === cur.id);
            if (refreshed) return refreshed;
          }
          if (typeof window !== 'undefined' && window.innerWidth >= 1280 && !cur) {
            return list[0] || null;
          }
          return cur;
        });
      } else {
        const query = { page, size: pageSize };
        if (statusFilter !== 'ALL') query.status = statusFilter;
        if (categoryFilter) query.category = categoryFilter;
        if (debouncedSearch) query.search = debouncedSearch;
        const data = await api.get('/api/admin/emergency/applications', query);
        const list = data?.content || [];
        setApplications(list);
        setKnownCategories((prev) => [...new Set([...prev, ...list.map((a) => a.category).filter(Boolean)])].sort());
        setTotalPages(data?.totalPages || 1);
        setTotalElements(data?.totalElements ?? list.length);
        setSelectedWorker(null);
        setSelectedKyc(null);
        setSelectedApp((cur) => {
          if (cur) {
            const updated = list.find((a) => a.id === cur.id);
            if (updated) return updated;
          }
          if (typeof window !== 'undefined' && window.innerWidth >= 1280 && !cur) {
            return list[0] || null;
          }
          return cur;
        });
      }
    } catch {
      toast.error("Ma'lumotlarni yuklashda xatolik yuz berdi");
    } finally {
      setLoading(false);
    }
  }, [statusFilter, kycSubStatus, categoryFilter, debouncedSearch, page, pageSize, toast]);

  useEffect(() => {
    fetchStats();
  }, [fetchStats]);

  useEffect(() => {
    fetchList();
  }, [fetchList]);

  async function toggleWorkerKyc(worker) {
    setSubmitting(true);
    try {
      await api.patch(`/api/admin/users/${worker.id}/verified?verified=${!worker.workerVerified}`);
      toast.success(worker.workerVerified ? 'KYC tasdiq bekor qilindi' : 'Usta KYC tasdiqlandi');
      fetchStats();
      fetchList();
    } catch (e) {
      toast.error(e instanceof ApiError ? e.message : 'Xatolik yuz berdi');
    } finally {
      setSubmitting(false);
    }
  }

  const categories = knownCategories;
  const filteredApps = applications;

  async function handleApprove(app) {
    if (!window.confirm(`${app.workerFullName} arizasini va hujjatlarini tasdiqlaysizmi?`)) return;
    setSubmitting(true);
    try {
      await api.post(`/api/admin/emergency/applications/${app.id}/approve`, {});
      toast.success(`${app.workerFullName} tasdiqlandi`);
      fetchStats();
      fetchList();
    } catch (e) {
      toast.error(e instanceof ApiError ? e.message : 'Tasdiqlashda xatolik');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleRejectSubmit(e) {
    e.preventDefault();
    if (!rejectModalApp) return;
    setSubmitting(true);
    try {
      await api.post(`/api/admin/emergency/applications/${rejectModalApp.id}/reject`, {
        reason: rejectionReason.trim(),
      });
      toast.success('Ariza rad etildi');
      setRejectModalApp(null);
      setRejectionReason('');
      fetchStats();
      fetchList();
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : 'Rad etishda xatolik');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleApproveKyc(sub) {
    if (!window.confirm(`${sub.fullName} uchun shaxsni tasdiqlash (KYC) ni ma'qullaysizmi?`)) return;
    setSubmitting(true);
    try {
      await api.post(`/api/admin/kyc/submissions/${sub.id}/approve`, {});
      toast.success(`${sub.fullName} KYC tasdiqlandi`);
      fetchStats();
      fetchList();
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : 'Tasdiqlashda xatolik');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleRejectKycSubmit(e) {
    e.preventDefault();
    if (!rejectModalKyc) return;
    setSubmitting(true);
    try {
      await api.post(`/api/admin/kyc/submissions/${rejectModalKyc.id}/reject`, {
        reason: rejectionReason.trim(),
      });
      toast.success('KYC arizasi rad etildi');
      setRejectModalKyc(null);
      setRejectionReason('');
      fetchStats();
      fetchList();
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : 'Rad etishda xatolik');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleToggleEmergency(app) {
    if (!app.workerId) return;
    try {
      const next = !app.workerCurrentlyEmergency;
      await api.post(`/api/admin/emergency/workers/${app.workerId}/toggle?emergency=${next}`);
      toast.success(next ? '24/7 tezkor maqomi yoqildi' : "24/7 maqomi o'chirildi");
      fetchStats();
      fetchList();
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : 'Xatolik yuz berdi');
    }
  }

  function handleExport() {
    if (isKycMode) {
      if (!kycSubmissions.length) return toast.error("Eksport qilish uchun ma'lumot yo'q");
      exportCsv(
        'ishchi-kyc-arizalar.csv',
        ['KYC ID', 'User ID', 'F.I.Sh', 'Rol', 'Telefon', 'Hujjat turi', 'Hujjat raqami', 'Holat', 'Sana'],
        kycSubmissions.map((k) => [
          k.id,
          k.userId,
          k.fullName || '',
          k.role === 'EMPLOYER' ? 'Ish beruvchi' : 'Ishchi',
          k.phone,
          k.documentType === 'PASSPORT' ? 'Pasport' : 'ID karta',
          k.documentNumber || '',
          STATUS_META[k.status]?.label || k.status,
          formatShortDateUz(k.submittedAt),
        ])
      );
      toast.success('KYC ro‘yxati CSV yuklandi');
      return;
    }
    if (statusFilter === 'WORKERS') {
      if (!workers.length) return toast.error("Eksport qilish uchun ma'lumot yo'q");
      exportCsv(
        'ishchi-ustalar.csv',
        ['ID', 'Ism-familiya', 'Telefon', 'Hudud', 'KYC', 'Reyting', 'Holat', 'Sana'],
        workers.map((w) => [
          w.id,
          w.fullName || '',
          w.phone,
          w.regionName || '',
          w.workerVerified ? 'Tasdiqlangan' : 'Kutilmoqda',
          w.ratingAverage ? w.ratingAverage.toFixed(1) : '—',
          w.active ? 'Faol' : 'Bloklangan',
          formatShortDateUz(w.createdAt),
        ])
      );
      toast.success('Ustalar CSV yuklandi');
      return;
    }
    if (!filteredApps.length) return toast.error("Eksport qilish uchun ma'lumot yo'q");
    exportCsv(
      'ishchi-ustalar-kyc.csv',
      ['Ariza ID', 'Usta', 'Yo‘nalish', 'Telefon', 'Tajriba (yil)', 'Holat', '24/7 Faol', 'Sana'],
      filteredApps.map((a) => [
        a.id,
        a.workerFullName,
        a.category,
        a.phone,
        a.experienceYears ?? 0,
        STATUS_META[a.status]?.label || a.status,
        a.workerCurrentlyEmergency ? 'Ha' : "Yo'q",
        formatShortDateUz(a.createdAt),
      ])
    );
    toast.success('Eksport tayyor');
  }

  const allTotal = (stats.approvedCount || 0) + (stats.pendingCount || 0) + (stats.rejectedCount || 0);
  const kycVerifiedWorkers = Math.max(0, (globalStats?.totalWorkers || 0) - (globalStats?.unverifiedWorkers || 0));
  const kycVerifiedPct =
    globalStats?.totalWorkers > 0 ? ((kycVerifiedWorkers / globalStats.totalWorkers) * 100).toFixed(1) : '0.0';
  const hasFilters = statusFilter !== 'WORKERS' || categoryFilter || searchQuery;

  return (
    <div className="space-y-4">
      <PageHeader
        title="Ustalar va KYC"
        subtitle="Ustalarni boshqarish, identifikatsiya (KYC) hujjatlari va 24/7 shartnoma arizalari"
        badge={
          (kycStats.pendingCount > 0 || stats.pendingCount > 0) && (
            <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11.5px] font-bold bg-rose-500/12 text-rose-600 border border-rose-500/20">
              KYC navbati: {kycStats.pendingCount} · 24/7: {stats.pendingCount}
            </span>
          )
        }
        actions={
          <>
            <button
              type="button"
              onClick={handleExport}
              className="btn bg-surface border border-line text-text hover:bg-bg inline-flex items-center gap-1.5"
            >
              <Download size={15} /> Export
            </button>
            <button
              type="button"
              onClick={() => {
                fetchStats();
                fetchList();
              }}
              className="btn btn-primary inline-flex items-center gap-1.5"
            >
              <RefreshCw size={14} className={loading ? 'animate-spin' : ''} /> Yangilash
            </button>
          </>
        }
      />

      {/* 4 Pastel KPI Cards backed by live DB totals */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <KpiCard
          icon={HardHat}
          tone="blue"
          label="Jami ustalar"
          value={globalStats ? fmt(globalStats.totalWorkers) : '—'}
          sub={globalStats && <GrowthDelta pct={globalStats.workersGrowthPct} suffix="o'sish" />}
          active={statusFilter === 'WORKERS'}
          onClick={() => {
            setStatusFilter('WORKERS');
            setPage(0);
          }}
        />
        <KpiCard
          icon={ShieldCheck}
          tone="emerald"
          label="KYC tasdiqlangan"
          value={globalStats ? fmt(kycVerifiedWorkers) : '—'}
          sub={<span className="text-text-secondary">({kycVerifiedPct}%) · Tasdiqlangan KYC: {kycStats.approvedCount}</span>}
          active={statusFilter === 'KYC_ALL'}
          onClick={() => {
            setStatusFilter('KYC_ALL');
            setKycSubStatus('');
            setPage(0);
          }}
        />
        <KpiCard
          icon={Clock}
          tone="amber"
          label="KYC tekshiruv navbati"
          value={fmt(kycStats.pendingCount)}
          sub={<span className="text-amber-600">Pasport + Selfie arizalari</span>}
          active={statusFilter === 'KYC_PENDING'}
          onClick={() => {
            setStatusFilter('KYC_PENDING');
            setPage(0);
          }}
        />
        <KpiCard
          icon={Zap}
          tone="rose"
          label="24/7 Shartnoma navbati"
          value={fmt(stats.pendingCount)}
          sub={<span className="text-text-secondary">24/7 usta: {stats.totalSpecialists} · Rad: {stats.rejectedCount}</span>}
          active={statusFilter === 'PENDING'}
          onClick={() => {
            setStatusFilter('PENDING');
            setPage(0);
          }}
        />
      </div>

      {/* Split Workspace */}
      <div className="flex items-start gap-4">
        <div className="flex-1 min-w-0 space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <PillTabs
              value={statusFilter}
              onChange={(v) => {
                setStatusFilter(v);
                setPage(0);
                setSearchParams(v === 'WORKERS' ? {} : { tab: v }, { replace: true });
              }}
              tabs={[
                { value: 'WORKERS', label: 'Barcha ustalar', count: globalStats?.totalWorkers },
                { value: 'KYC_PENDING', label: 'KYC kutilmoqda', count: kycStats.pendingCount },
                { value: 'KYC_ALL', label: 'Barcha KYC', count: kycStats.totalCount },
                { value: 'ALL', label: 'Shartnoma arizalari', count: allTotal },
                { value: 'PENDING', label: '24/7 kutilmoqda', count: stats.pendingCount },
                { value: 'APPROVED', label: '24/7 tasdiqlangan', count: stats.approvedCount },
                { value: 'REJECTED', label: '24/7 rad etilgan', count: stats.rejectedCount },
              ]}
            />
          </div>

          <div className="card !p-0 overflow-hidden">
            {/* Toolbar */}
            <div className="flex flex-wrap items-center gap-2 p-3 border-b border-line bg-bg/40">
              <div className="relative flex-1 min-w-[200px]">
                <Search size={15} className="absolute left-3 top-1/2 -translate-y-1/2 text-text-secondary" />
                <input
                  type="text"
                  className="input w-full !pl-9 !py-1.5 text-[13px]"
                  placeholder="Usta nomi, telefon, pasport yoki kasb..."
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                />
              </div>

              {statusFilter === 'KYC_ALL' && (
                <select
                  className="select !py-1.5 text-[12.5px] max-w-full"
                  value={kycSubStatus}
                  onChange={(e) => {
                    setKycSubStatus(e.target.value);
                    setPage(0);
                  }}
                >
                  <option value="">Barcha KYC holatlari</option>
                  <option value="PENDING">Tekshirilmoqda</option>
                  <option value="APPROVED">Tasdiqlangan</option>
                  <option value="REJECTED">Rad etilgan</option>
                </select>
              )}

              {!isKycMode && statusFilter !== 'WORKERS' && (
                <select
                  className="select !py-1.5 text-[12.5px] max-w-full"
                  value={categoryFilter}
                  onChange={(e) => {
                    setCategoryFilter(e.target.value);
                    setPage(0);
                  }}
                >
                  <option value="">Kasb (barchasi)</option>
                  {categories.map((c) => (
                    <option key={c} value={c}>
                      {c}
                    </option>
                  ))}
                </select>
              )}

              {hasFilters && (
                <button
                  type="button"
                  onClick={() => {
                    setStatusFilter('WORKERS');
                    setKycSubStatus('');
                    setCategoryFilter('');
                    setSearchQuery('');
                    setPage(0);
                  }}
                  className="btn bg-surface border border-line text-primary hover:bg-bg inline-flex items-center gap-1 !py-1.5 text-[12.5px]"
                >
                  <FilterX size={14} /> Filtrlarni tozalash
                </button>
              )}

              {!isKycMode && statusFilter !== 'WORKERS' && (
                <div className="flex items-center border border-line rounded-lg overflow-hidden ml-auto">
                  <button
                    type="button"
                    onClick={() => setViewMode('list')}
                    aria-label="Jadval ko'rinishi"
                    className={`p-1.5 border-0 cursor-pointer ${
                      viewMode === 'list' ? 'bg-[#2563EB] text-white' : 'bg-surface text-text-secondary'
                    }`}
                  >
                    <List size={15} />
                  </button>
                  <button
                    type="button"
                    onClick={() => setViewMode('grid')}
                    aria-label="Karta ko'rinishi"
                    className={`p-1.5 border-0 cursor-pointer ${
                      viewMode === 'grid' ? 'bg-[#2563EB] text-white' : 'bg-surface text-text-secondary'
                    }`}
                  >
                    <LayoutGrid size={15} />
                  </button>
                </div>
              )}
            </div>

            {isKycMode ? (
              <>
                <div className="hidden md:block overflow-x-auto">
                  <table className="w-full border-collapse text-[13px]">
                    <thead>
                      <tr className="bg-bg/50 border-b border-line">
                        <th className="py-2.5 px-3 text-left text-[11px] font-bold text-text-secondary">Foydalanuvchi</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Rol</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Telefon</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Hujjat</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Holat</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Yuborilgan</th>
                      </tr>
                    </thead>
                    <tbody className={loading ? 'opacity-60' : ''}>
                      {kycSubmissions.map((k) => {
                        const meta = STATUS_META[k.status] || STATUS_META.PENDING;
                        const isSelected = selectedKyc?.id === k.id;
                        return (
                          <tr
                            key={k.id}
                            onClick={() => setSelectedKyc(k)}
                            className={`border-b border-line last:border-b-0 cursor-pointer transition-colors hover:bg-primary/[0.04] ${
                              isSelected ? 'bg-primary/[0.07]' : ''
                            }`}
                          >
                            <td className="py-2.5 px-3">
                              <div className="flex items-center gap-2.5 min-w-0">
                                {k.avatarUrl ? (
                                  <img
                                    src={k.avatarUrl}
                                    alt=""
                                    className="w-9 h-9 rounded-full object-cover border border-line shrink-0"
                                  />
                                ) : (
                                  <span className="w-9 h-9 rounded-full bg-primary/14 text-primary font-extrabold text-[12px] grid place-items-center shrink-0">
                                    {initialsOf(k.fullName)}
                                  </span>
                                )}
                                <div className="min-w-0">
                                  <div className="font-bold text-text truncate max-w-[165px]">{k.fullName}</div>
                                  <div className="text-[11px] text-text-secondary tabular-nums">
                                    ID: #{k.userId} · KYC #{k.id}
                                  </div>
                                </div>
                              </div>
                            </td>
                            <td className="py-2.5 px-2.5">
                              <span
                                className={`inline-flex items-center px-2 py-0.5 rounded-full text-[11px] font-bold ${
                                  k.role === 'EMPLOYER'
                                    ? 'bg-indigo-500/12 text-indigo-600'
                                    : 'bg-blue-500/12 text-blue-600'
                                }`}
                              >
                                {k.role === 'EMPLOYER' ? 'Ish beruvchi' : 'Ishchi'}
                              </span>
                            </td>
                            <td className="py-2.5 px-2.5 text-text tabular-nums whitespace-nowrap">{k.phone}</td>
                            <td className="py-2.5 px-2.5 text-text-secondary">
                              {k.documentType === 'PASSPORT' ? 'Pasport' : 'ID karta'}
                              {k.documentNumber ? ` · ${k.documentNumber}` : ''}
                            </td>
                            <td className="py-2.5 px-2.5">
                              <span className={`inline-flex items-center gap-1.5 px-2 py-0.5 rounded-full text-[11px] font-bold ${meta.pill}`}>
                                <span className={`w-1.5 h-1.5 rounded-full ${meta.dot}`} />
                                {meta.label}
                              </span>
                            </td>
                            <td className="py-2.5 px-2.5 text-text-secondary whitespace-nowrap tabular-nums">
                              {formatShortDateUz(k.submittedAt)}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>

                <div className="md:hidden divide-y divide-line">
                  {kycSubmissions.map((k) => {
                    const meta = STATUS_META[k.status] || STATUS_META.PENDING;
                    return (
                      <button
                        key={k.id}
                        type="button"
                        onClick={() => setSelectedKyc(k)}
                        className="w-full p-3.5 bg-transparent border-0 text-left flex items-center justify-between gap-3 cursor-pointer"
                      >
                        <div className="min-w-0">
                          <div className="font-bold text-[13.5px] text-text truncate">{k.fullName}</div>
                          <div className="text-[12px] text-text-secondary truncate">
                            {k.role === 'EMPLOYER' ? 'Ish beruvchi' : 'Ishchi'} · {k.phone}
                          </div>
                        </div>
                        <span className={`px-2 py-0.5 rounded-full text-[11px] font-bold shrink-0 ${meta.pill}`}>
                          {meta.label}
                        </span>
                      </button>
                    );
                  })}
                </div>

                {kycSubmissions.length === 0 && !loading && (
                  <div className="empty-state">KYC arizalari topilmadi</div>
                )}
              </>
            ) : statusFilter === 'WORKERS' ? (
              <>
                <div className="hidden md:block overflow-x-auto">
                  <table className="w-full border-collapse text-[13px]">
                    <thead>
                      <tr className="bg-bg/50 border-b border-line">
                        <th className="py-2.5 px-3 text-left text-[11px] font-bold text-text-secondary">Usta</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Hudud</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Telefon</th>
                        <th className="py-2.5 px-2 text-center text-[11px] font-bold text-text-secondary">Reyting</th>
                        <th className="py-2.5 px-2 text-center text-[11px] font-bold text-text-secondary">KYC</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Holat</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Sana</th>
                      </tr>
                    </thead>
                    <tbody className={loading ? 'opacity-60' : ''}>
                      {workers.map((w) => {
                        const isSelected = selectedWorker?.id === w.id;
                        return (
                          <tr
                            key={w.id}
                            onClick={() => setSelectedWorker(w)}
                            className={`border-b border-line last:border-b-0 cursor-pointer transition-colors hover:bg-primary/[0.04] ${
                              isSelected ? 'bg-primary/[0.07]' : ''
                            }`}
                          >
                            <td className="py-2.5 px-3">
                              <div className="flex items-center gap-2.5 min-w-0">
                                {w.avatarUrl ? (
                                  <img
                                    src={w.avatarUrl}
                                    alt=""
                                    className="w-9 h-9 rounded-full object-cover border border-line shrink-0"
                                  />
                                ) : (
                                  <span className="w-9 h-9 rounded-full bg-primary/14 text-primary font-extrabold text-[12px] grid place-items-center shrink-0">
                                    {initialsOf(w.fullName)}
                                  </span>
                                )}
                                <div className="min-w-0">
                                  <div className="font-bold text-text truncate max-w-[165px]">
                                    {w.fullName || 'Ism kiritilmagan'}
                                  </div>
                                  <div className="text-[11px] text-text-secondary tabular-nums">ID: #{w.id}</div>
                                </div>
                              </div>
                            </td>
                            <td className="py-2.5 px-2.5 text-text-secondary max-w-[130px] truncate">
                              {w.regionName || '—'}
                            </td>
                            <td className="py-2.5 px-2.5 text-text tabular-nums whitespace-nowrap">{w.phone}</td>
                            <td className="py-2.5 px-2 text-center font-semibold text-text tabular-nums">
                              {w.ratingCount > 0 ? (
                                <span className="inline-flex items-center gap-1">
                                  <Star size={12} className="text-amber-500" fill="currentColor" />
                                  {w.ratingAverage?.toFixed(1)}
                                </span>
                              ) : (
                                '—'
                              )}
                            </td>
                            <td className="py-2.5 px-2 text-center">
                              {w.workerVerified ? (
                                <span title="KYC tasdiqlangan" className="inline-flex text-emerald-600">
                                  <CheckCircle2 size={17} />
                                </span>
                              ) : (
                                <span title="KYC tasdiqlanmagan" className="inline-flex text-amber-500">
                                  <Clock size={17} />
                                </span>
                              )}
                            </td>
                            <td className="py-2.5 px-2.5">
                              <span
                                className={`inline-flex items-center gap-1.5 px-2 py-0.5 rounded-full text-[11px] font-bold ${
                                  w.active ? 'bg-emerald-500/12 text-emerald-600' : 'bg-rose-500/12 text-rose-600'
                                }`}
                              >
                                <span className={`w-1.5 h-1.5 rounded-full ${w.active ? 'bg-emerald-500' : 'bg-rose-500'}`} />
                                {w.active ? 'Faol' : 'Bloklangan'}
                              </span>
                            </td>
                            <td className="py-2.5 px-2.5 text-text-secondary whitespace-nowrap tabular-nums">
                              {formatShortDateUz(w.createdAt)}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>

                <div className="md:hidden divide-y divide-line">
                  {workers.map((w) => (
                    <button
                      key={w.id}
                      type="button"
                      onClick={() => setSelectedWorker(w)}
                      className="w-full p-3.5 bg-transparent border-0 text-left flex items-center justify-between gap-3 cursor-pointer"
                    >
                      <div className="min-w-0">
                        <div className="font-bold text-[13.5px] text-text truncate">{w.fullName || w.phone}</div>
                        <div className="text-[12px] text-text-secondary truncate">
                          {w.regionName || 'Hudud yo‘q'} · {w.phone}
                        </div>
                      </div>
                      <span
                        className={`px-2 py-0.5 rounded-full text-[11px] font-bold shrink-0 ${
                          w.workerVerified ? 'bg-emerald-500/12 text-emerald-600' : 'bg-amber-500/12 text-amber-600'
                        }`}
                      >
                        {w.workerVerified ? 'KYC ✓' : 'Kutilmoqda'}
                      </span>
                    </button>
                  ))}
                </div>

                {workers.length === 0 && !loading && <div className="empty-state">Ustalar topilmadi</div>}
              </>
            ) : viewMode === 'list' ? (
              <>
                <div className="hidden md:block overflow-x-auto">
                  <table className="w-full border-collapse text-[13px]">
                    <thead>
                      <tr className="bg-bg/50 border-b border-line">
                        <th className="py-2.5 px-3 text-left text-[11px] font-bold text-text-secondary">Usta</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Yo&apos;nalish</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Telefon</th>
                        <th className="py-2.5 px-2 text-center text-[11px] font-bold text-text-secondary">Tajriba</th>
                        <th className="py-2.5 px-2 text-center text-[11px] font-bold text-text-secondary">24/7</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Holat</th>
                        <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Sana</th>
                      </tr>
                    </thead>
                    <tbody className={loading ? 'opacity-60' : ''}>
                      {filteredApps.map((app) => {
                        const meta = STATUS_META[app.status] || STATUS_META.PENDING;
                        const isSelected = selectedApp?.id === app.id;
                        return (
                          <tr
                            key={app.id}
                            onClick={() => setSelectedApp(app)}
                            className={`border-b border-line last:border-b-0 cursor-pointer transition-colors hover:bg-primary/[0.04] ${
                              isSelected ? 'bg-primary/[0.07]' : ''
                            }`}
                          >
                            <td className="py-2.5 px-3">
                              <div className="flex items-center gap-2.5 min-w-0">
                                {app.workerAvatarUrl ? (
                                  <img
                                    src={app.workerAvatarUrl}
                                    alt=""
                                    className="w-9 h-9 rounded-full object-cover border border-line shrink-0"
                                  />
                                ) : (
                                  <span className="w-9 h-9 rounded-full bg-primary/14 text-primary font-extrabold text-[12px] grid place-items-center shrink-0">
                                    {initialsOf(app.workerFullName)}
                                  </span>
                                )}
                                <div className="min-w-0">
                                  <div className="font-bold text-text truncate max-w-[165px]">
                                    {app.workerFullName}
                                  </div>
                                  <div className="text-[11px] text-text-secondary tabular-nums">
                                    ID: #{app.workerId || app.id}
                                  </div>
                                </div>
                              </div>
                            </td>
                            <td className="py-2.5 px-2.5">
                              <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-blue-500/12 text-blue-600 dark:text-blue-400">
                                <Wrench size={11} />
                                {app.category || 'Umumiy'}
                              </span>
                            </td>
                            <td className="py-2.5 px-2.5 text-text tabular-nums whitespace-nowrap">{app.phone}</td>
                            <td className="py-2.5 px-2 text-center font-semibold text-text tabular-nums">
                              {app.experienceYears != null ? `${app.experienceYears} yil` : '—'}
                            </td>
                            <td className="py-2.5 px-2 text-center">
                              {app.workerCurrentlyEmergency ? (
                                <span title="24/7 Faol" className="inline-flex text-emerald-600">
                                  <Zap size={16} fill="currentColor" />
                                </span>
                              ) : (
                                <span className="text-text-secondary">—</span>
                              )}
                            </td>
                            <td className="py-2.5 px-2.5">
                              <span className={`inline-flex items-center gap-1.5 px-2 py-0.5 rounded-full text-[11px] font-bold ${meta.pill}`}>
                                <span className={`w-1.5 h-1.5 rounded-full ${meta.dot}`} />
                                {meta.label}
                              </span>
                            </td>
                            <td className="py-2.5 px-2.5 text-text-secondary whitespace-nowrap tabular-nums">
                              {formatShortDateUz(app.createdAt)}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>

                {/* Mobile List Cards (< 768px) */}
                <div className="md:hidden divide-y divide-line">
                  {filteredApps.map((app) => {
                    const meta = STATUS_META[app.status] || STATUS_META.PENDING;
                    return (
                      <button
                        key={app.id}
                        type="button"
                        onClick={() => setSelectedApp(app)}
                        className="w-full p-3.5 bg-transparent border-0 text-left flex items-center justify-between gap-3 cursor-pointer"
                      >
                        <div className="min-w-0">
                          <div className="font-bold text-[13.5px] text-text truncate">{app.workerFullName}</div>
                          <div className="text-[12px] text-text-secondary truncate">
                            {app.category} · {app.phone}
                          </div>
                        </div>
                        <span className={`px-2 py-0.5 rounded-full text-[11px] font-bold shrink-0 ${meta.pill}`}>
                          {meta.label}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </>
            ) : (
              <div className="p-3 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
                {filteredApps.map((app) => {
                  const meta = STATUS_META[app.status] || STATUS_META.PENDING;
                  return (
                    <button
                      key={app.id}
                      type="button"
                      onClick={() => setSelectedApp(app)}
                      className={`p-3.5 rounded-xl border text-left bg-bg/40 hover:bg-bg cursor-pointer font-sans transition-all ${
                        selectedApp?.id === app.id ? 'border-primary ring-2 ring-primary/20' : 'border-line'
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2 mb-2">
                        <span className="font-bold text-[13.5px] text-text truncate">{app.workerFullName}</span>
                        <span className={`px-2 py-0.5 rounded-full text-[10.5px] font-bold ${meta.pill}`}>
                          {meta.label}
                        </span>
                      </div>
                      <div className="text-[12px] text-text-secondary">{app.category}</div>
                      <div className="text-[12px] font-medium text-text mt-1 tabular-nums">{app.phone}</div>
                    </button>
                  );
                })}
              </div>
            )}

            {!isKycMode && statusFilter !== 'WORKERS' && filteredApps.length === 0 && !loading && (
              <div className="empty-state">Arizalar topilmadi</div>
            )}

            <DataPagination
              page={page}
              pageSize={pageSize}
              totalElements={totalElements}
              totalPages={totalPages}
              onPageChange={setPage}
              onPageSizeChange={(s) => {
                setPageSize(s);
                setPage(0);
              }}
            />
          </div>
        </div>

        {/* Right Split KYC Inspector */}
        <InspectorPanel
          open={Boolean(selectedKyc || selectedApp || selectedWorker)}
          onClose={() => {
            setSelectedKyc(null);
            setSelectedApp(null);
            setSelectedWorker(null);
          }}
          title={selectedKyc?.fullName || selectedApp?.workerFullName || selectedWorker?.fullName || selectedWorker?.phone}
        >
          {selectedKyc ? (
            <UserKycInspector
              submission={selectedKyc}
              submitting={submitting}
              onClose={() => setSelectedKyc(null)}
              onApprove={() => handleApproveKyc(selectedKyc)}
              onReject={() => setRejectModalKyc(selectedKyc)}
              onPreviewPhoto={(src, title) => setPreviewPhoto({ src, title })}
            />
          ) : selectedApp ? (
            <KycInspector
              app={selectedApp}
              submitting={submitting}
              onClose={() => setSelectedApp(null)}
              onApprove={() => handleApprove(selectedApp)}
              onReject={() => setRejectModalApp(selectedApp)}
              onToggleEmergency={() => handleToggleEmergency(selectedApp)}
              onPreviewPhoto={(src, title) => setPreviewPhoto({ src, title })}
            />
          ) : selectedWorker ? (
            <WorkerKycInspector
              worker={selectedWorker}
              submitting={submitting}
              onClose={() => setSelectedWorker(null)}
              onToggleKyc={() => toggleWorkerKyc(selectedWorker)}
            />
          ) : null}
        </InspectorPanel>
      </div>

      {/* Reject Reason Modal (Emergency) */}
      {rejectModalApp && (
        <Modal title={`Rad etish — ${rejectModalApp.workerFullName}`} onClose={() => setRejectModalApp(null)}>
          <form onSubmit={handleRejectSubmit} className="space-y-3">
            <div className="field">
              <label>Rad etish sababi (foydalanuvchiga yuboriladi)</label>
              <textarea
                rows={4}
                required
                value={rejectionReason}
                onChange={(e) => setRejectionReason(e.target.value)}
                placeholder="Masalan: Pasport rasmi xira tushgan yoki ma'lumotlar mos kelmadi..."
              />
            </div>
            <div className="modal-actions">
              <button type="button" className="btn btn-outline" onClick={() => setRejectModalApp(null)}>
                Bekor qilish
              </button>
              <button type="submit" className="btn bg-danger text-white" disabled={submitting || !rejectionReason.trim()}>
                {submitting ? 'Yuborilmoqda...' : 'Rad etish'}
              </button>
            </div>
          </form>
        </Modal>
      )}

      {/* Reject Reason Modal (General KYC) */}
      {rejectModalKyc && (
        <Modal title={`KYC rad etish — ${rejectModalKyc.fullName}`} onClose={() => setRejectModalKyc(null)}>
          <form onSubmit={handleRejectKycSubmit} className="space-y-3">
            <div className="field">
              <label>Rad etish sababi (foydalanuvchiga yuboriladi)</label>
              <textarea
                rows={4}
                required
                value={rejectionReason}
                onChange={(e) => setRejectionReason(e.target.value)}
                placeholder="Masalan: Selfie xira yoki pasport ma'lumotlari aniq ko'rinmayapti..."
              />
            </div>
            <div className="modal-actions">
              <button type="button" className="btn btn-outline" onClick={() => setRejectModalKyc(null)}>
                Bekor qilish
              </button>
              <button type="submit" className="btn bg-danger text-white" disabled={submitting || !rejectionReason.trim()}>
                {submitting ? 'Yuborilmoqda...' : 'Rad etish'}
              </button>
            </div>
          </form>
        </Modal>
      )}

      <LightboxModal
        src={previewPhoto?.src}
        title={previewPhoto?.title}
        onClose={() => setPreviewPhoto(null)}
      />
    </div>
  );
}

function KycInspector({
  app,
  submitting,
  onClose,
  onApprove,
  onReject,
  onToggleEmergency,
  onPreviewPhoto,
}) {
  const toast = useToast();
  const navigate = useNavigate();
  const [tab, setTab] = useState('kyc'); // kyc | profil | hujjatlar
  const meta = STATUS_META[app.status] || STATUS_META.PENDING;

  const docs = [
    { key: 'front', label: 'Pasport (old)', url: app.passportPhotoUrl },
    { key: 'back', label: 'Pasport (orqa)', url: app.passportBackUrl },
    { key: 'cert', label: 'Sertifikat / Selfie', url: app.certificateUrl },
    { key: 'tools', label: 'Asboblar rasmi', url: app.toolsPhotoUrl },
  ].filter((d) => d.url);

  return (
    <div className="flex flex-col">
      <div className="flex items-center justify-between px-4 pt-3.5 pb-2">
        <span className="text-[11.5px] font-bold uppercase tracking-wider text-text-secondary">
          KYC &amp; Shartnoma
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

      {/* Header Identity */}
      <div className="px-4 pb-3 flex items-center gap-3">
        {app.workerAvatarUrl ? (
          <img
            src={app.workerAvatarUrl}
            alt=""
            className="w-13 h-13 rounded-full object-cover border border-line shrink-0"
          />
        ) : (
          <span className="w-13 h-13 rounded-full bg-primary/14 text-primary font-extrabold text-[17px] grid place-items-center shrink-0">
            {initialsOf(app.workerFullName)}
          </span>
        )}
        <div className="min-w-0 flex-1">
          <div className="flex items-center gap-1.5">
            <span className="font-extrabold text-[15.5px] text-text truncate">{app.workerFullName}</span>
            {app.status === 'APPROVED' && <ShieldCheck size={16} className="text-[#2563EB] shrink-0" />}
          </div>
          <div className="text-[11.5px] text-text-secondary tabular-nums">
            Ariza #{app.id} {app.workerId ? `· Usta #${app.workerId}` : ''}
          </div>
          <div className="flex flex-wrap items-center gap-1.5 mt-1.5">
            <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10.5px] font-bold ${meta.pill}`}>
              <span className={`w-1.5 h-1.5 rounded-full ${meta.dot}`} />
              {meta.label}
            </span>
            {app.workerCurrentlyEmergency && (
              <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10.5px] font-bold bg-indigo-500/12 text-indigo-600">
                <Zap size={10} /> 24/7 Faol
              </span>
            )}
          </div>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex border-b border-line px-4 gap-4">
        {[
          { key: 'kyc', label: 'KYC' },
          { key: 'profil', label: 'Profil' },
          { key: 'hujjatlar', label: `Hujjatlar (${docs.length})` },
        ].map((t) => (
          <button
            key={t.key}
            type="button"
            onClick={() => setTab(t.key)}
            className={[
              'py-2 text-[12.5px] font-bold bg-transparent border-0 border-b-2 cursor-pointer whitespace-nowrap font-sans',
              tab === t.key ? 'border-[#2563EB] text-[#2563EB]' : 'border-transparent text-text-secondary',
            ].join(' ')}
          >
            {t.label}
          </button>
        ))}
      </div>

      <div className="p-4 space-y-3.5">
        {tab === 'kyc' && (
          <>
            <div>
              <div className="text-[12px] font-extrabold text-text mb-2">Identifikatsiya ma&apos;lumotlari</div>
              <div className="space-y-2 text-[12.5px]">
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-2 text-text-secondary">
                    <Phone size={14} /> Telefon:
                  </span>
                  <button
                    type="button"
                    onClick={() =>
                      navigator.clipboard?.writeText(app.phone).then(() => toast.success('Telefon nusxalandi'), () => {})
                    }
                    className="bg-transparent border-0 p-0 font-semibold text-text cursor-pointer inline-flex items-center gap-1 tabular-nums"
                  >
                    {app.phone} <Copy size={12} className="text-text-secondary" />
                  </button>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-2 text-text-secondary">
                    <User size={14} /> Pasport:
                  </span>
                  <strong className="text-text truncate">{app.passportData || 'Kiritilmagan'}</strong>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-2 text-text-secondary">
                    <Wrench size={14} /> Yo&apos;nalish:
                  </span>
                  <strong className="text-text">{app.category || '—'}</strong>
                </div>
                {app.telegramUsername && (
                  <div className="flex items-center justify-between gap-2">
                    <span className="flex items-center gap-2 text-text-secondary">
                      <Send size={14} /> Telegram:
                    </span>
                    <strong className="text-primary">{app.telegramUsername}</strong>
                  </div>
                )}
              </div>
            </div>

            <div>
              <div className="text-[12px] font-extrabold text-text mb-2">Hujjatlar</div>
              {docs.length === 0 ? (
                <div className="p-3 rounded-xl bg-bg border border-line text-[12px] text-text-secondary text-center">
                  Hujjat rasmlari yuklanmagan
                </div>
              ) : (
                <div className="grid grid-cols-3 gap-2">
                  {docs.map((d) => (
                    <button
                      key={d.key}
                      type="button"
                      onClick={() => onPreviewPhoto(d.url, `${app.workerFullName} — ${d.label}`)}
                      className="group relative rounded-xl overflow-hidden border border-line bg-bg p-0 cursor-pointer text-left"
                    >
                      <img src={d.url} alt={d.label} className="w-full h-20 object-cover block" />
                      <div className="px-1.5 py-1 text-[10px] font-semibold text-text-secondary truncate text-center">
                        {d.label}
                      </div>
                    </button>
                  ))}
                </div>
              )}
            </div>
          </>
        )}

        {tab === 'profil' && (
          <div className="space-y-2.5 text-[12.5px]">
            <div className="flex justify-between py-1.5 border-b border-line">
              <span className="text-text-secondary">Tajriba</span>
              <strong>{app.experienceYears != null ? `${app.experienceYears} yil` : '—'}</strong>
            </div>
            <div className="flex justify-between py-1.5 border-b border-line">
              <span className="text-text-secondary">Ariza sanasi</span>
              <strong>{formatDateTimeUz(app.createdAt)}</strong>
            </div>
            {app.reviewedAt && (
              <div className="flex justify-between py-1.5 border-b border-line">
                <span className="text-text-secondary">Ko&apos;rilgan sana</span>
                <strong>{formatDateTimeUz(app.reviewedAt)}</strong>
              </div>
            )}
            {app.description && (
              <div className="p-2.5 rounded-xl bg-bg border border-line">
                <div className="text-[11px] font-bold text-text-secondary mb-1">Tavsif</div>
                <p className="m-0 text-[12.5px] text-text whitespace-pre-line">{app.description}</p>
              </div>
            )}
            {app.rejectionReason && (
              <div className="p-2.5 rounded-xl bg-rose-500/10 border border-rose-500/20 text-rose-700 dark:text-rose-300">
                <div className="text-[11px] font-bold mb-0.5">Rad etish sababi</div>
                <div className="text-[12px]">{app.rejectionReason}</div>
              </div>
            )}
          </div>
        )}

        {tab === 'hujjatlar' && (
          <div className="space-y-2.5">
            {docs.length === 0 ? (
              <div className="text-center py-6 text-[12.5px] text-text-secondary">Rasmlar topilmadi</div>
            ) : (
              docs.map((d) => (
                <button
                  key={d.key}
                  type="button"
                  onClick={() => onPreviewPhoto(d.url, `${app.workerFullName} — ${d.label}`)}
                  className="w-full rounded-xl overflow-hidden border border-line bg-bg p-0 cursor-pointer block text-left"
                >
                  <img src={d.url} alt={d.label} className="w-full h-40 object-cover block" />
                  <div className="px-3 py-1.5 text-[12px] font-bold text-text flex items-center justify-between">
                    <span>{d.label}</span>
                    <ExternalLink size={13} className="text-text-secondary" />
                  </div>
                </button>
              ))
            )}
          </div>
        )}

        {/* Action Stack matching mockup */}
        <div className="pt-2 space-y-2 border-t border-line">
          {app.status !== 'APPROVED' ? (
            <button
              type="button"
              disabled={submitting}
              onClick={onApprove}
              className="w-full py-2.5 px-3 rounded-xl border-0 bg-[#2563EB] hover:bg-[#1D4ED8] text-white font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-2 font-sans"
            >
              <Check size={15} /> Tasdiqlash (KYC &amp; 24/7)
            </button>
          ) : (
            <button
              type="button"
              onClick={onToggleEmergency}
              className="w-full py-2.5 px-3 rounded-xl border border-[#DBEAFE] bg-[#EFF6FF] hover:bg-[#DBEAFE]/70 text-[#1D4ED8] font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-2 font-sans"
            >
              <Zap size={15} /> {app.workerCurrentlyEmergency ? "24/7 maqomini o'chirish" : '24/7 maqomini yoqish'}
            </button>
          )}
          <div className="grid grid-cols-2 gap-2">
            {app.status !== 'REJECTED' && (
              <button
                type="button"
                disabled={submitting}
                onClick={onReject}
                className="py-2 px-3 rounded-xl border border-rose-200 bg-rose-50 hover:bg-rose-100 text-rose-600 font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans"
              >
                <XCircle size={14} /> Rad etish
              </button>
            )}
            <button
              type="button"
              onClick={() => navigate('/users', { state: { search: app.phone } })}
              className={`py-2 px-3 rounded-xl border border-line bg-bg hover:bg-surface text-text font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans ${
                app.status === 'REJECTED' ? 'col-span-2' : ''
              }`}
            >
              <Award size={14} /> Profilni ko&apos;rish
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}

function WorkerKycInspector({ worker, submitting, onClose, onToggleKyc }) {
  const navigate = useNavigate();
  const [profile, setProfile] = useState(null);

  useEffect(() => {
    setProfile(null);
    api.get(`/api/admin/users/${worker.id}/profile`).then(setProfile).catch(() => {});
  }, [worker.id]);

  return (
    <div className="flex flex-col">
      <div className="flex items-center justify-between px-4 pt-3.5 pb-2">
        <span className="text-[11.5px] font-bold uppercase tracking-wider text-text-secondary">Usta KYC profili</span>
        <button
          type="button"
          onClick={onClose}
          aria-label="Yopish"
          className="w-7 h-7 rounded-lg bg-bg border-0 text-text-secondary hover:text-text cursor-pointer grid place-items-center"
        >
          <X size={15} />
        </button>
      </div>

      <div className="px-4 pb-3 flex items-center gap-3">
        {worker.avatarUrl ? (
          <img src={worker.avatarUrl} alt="" className="w-13 h-13 rounded-full object-cover border border-line shrink-0" />
        ) : (
          <span className="w-13 h-13 rounded-full bg-primary/14 text-primary font-extrabold text-[17px] grid place-items-center shrink-0">
            {initialsOf(worker.fullName || worker.phone)}
          </span>
        )}
        <div className="min-w-0 flex-1">
          <div className="flex items-center gap-1.5">
            <span className="font-extrabold text-[15.5px] text-text truncate">{worker.fullName || worker.phone}</span>
            {worker.workerVerified && <BadgeCheck size={16} className="text-[#2563EB] shrink-0" />}
          </div>
          <div className="text-[11.5px] text-text-secondary tabular-nums">ID: #{worker.id}</div>
          <span
            className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10.5px] font-bold mt-1.5 ${
              worker.workerVerified ? 'bg-emerald-500/12 text-emerald-600' : 'bg-amber-500/12 text-amber-600'
            }`}
          >
            {worker.workerVerified ? 'KYC tasdiqlangan' : 'KYC tasdiqlanmagan'}
          </span>
        </div>
      </div>

      <div className="p-4 border-t border-line space-y-3 text-[12.5px]">
        <div className="flex items-center justify-between gap-2">
          <span className="flex items-center gap-2 text-text-secondary">
            <Phone size={14} /> Telefon:
          </span>
          <strong className="tabular-nums text-text">{worker.phone}</strong>
        </div>
        <div className="flex items-center justify-between gap-2">
          <span className="flex items-center gap-2 text-text-secondary">
            <MapPin size={14} /> Hudud:
          </span>
          <span className="text-text font-medium truncate">
            {[worker.regionName, worker.districtName].filter(Boolean).join(', ') || '—'}
          </span>
        </div>
        {profile?.professions?.length > 0 && (
          <div>
            <div className="text-text-secondary mb-1.5">Mutaxassisliklari:</div>
            <div className="flex flex-wrap gap-1.5">
              {profile.professions.map((p) => (
                <span key={p.id} className="px-2 py-0.5 rounded-lg bg-primary/10 text-primary text-[11.5px] font-semibold">
                  {p.name}
                </span>
              ))}
            </div>
          </div>
        )}
        {profile?.about && (
          <p className="m-0 p-2.5 rounded-xl bg-bg border border-line text-[12px] text-text whitespace-pre-line">
            {profile.about}
          </p>
        )}

        <div className="pt-2 space-y-2 border-t border-line">
          <button
            type="button"
            disabled={submitting}
            onClick={onToggleKyc}
            className={`w-full py-2.5 px-3 rounded-xl border-0 font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-2 font-sans ${
              worker.workerVerified
                ? 'bg-amber-500/15 text-amber-700 hover:bg-amber-500/25'
                : 'bg-[#2563EB] hover:bg-[#1D4ED8] text-white'
            }`}
          >
            <ShieldCheck size={15} />
            {worker.workerVerified ? 'KYC tasdiqini bekor qilish' : 'Ustani tasdiqlash (KYC)'}
          </button>
          <button
            type="button"
            onClick={() => navigate('/users', { state: { search: worker.phone } })}
            className="w-full py-2 px-3 rounded-xl border border-line bg-bg hover:bg-surface text-text font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans"
          >
            <ExternalLink size={14} /> Foydalanuvchilarda ochish
          </button>
        </div>
      </div>
    </div>
  );
}

function SecureKycImage({ submissionId, slot, label, onOpen }) {
  const [src, setSrc] = useState(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    let active = true;
    let objectUrl = null;
    setSrc(null);
    setFailed(false);

    const token = getAccessToken();
    fetch(`/api/admin/kyc/submissions/${submissionId}/documents/${slot}`, {
      headers: token ? { Authorization: `Bearer ${token}` } : {},
    })
      .then((res) => {
        if (!res.ok) throw new Error('fetch failed');
        return res.blob();
      })
      .then((blob) => {
        if (!active) return;
        objectUrl = URL.createObjectURL(blob);
        setSrc(objectUrl);
      })
      .catch(() => {
        if (active) setFailed(true);
      });

    return () => {
      active = false;
      if (objectUrl) URL.revokeObjectURL(objectUrl);
    };
  }, [submissionId, slot]);

  return (
    <button
      type="button"
      disabled={!src}
      onClick={() => src && onOpen(src)}
      className="group relative rounded-xl overflow-hidden border border-line bg-bg p-0 cursor-pointer text-left disabled:cursor-default"
    >
      {src ? (
        <img src={src} alt={label} className="w-full h-24 object-cover block" />
      ) : (
        <div className="w-full h-24 grid place-items-center text-[11px] text-text-secondary">
          {failed ? 'Yuklanmadi' : 'Yuklanmoqda...'}
        </div>
      )}
      <div className="px-1.5 py-1 text-[10px] font-semibold text-text-secondary truncate text-center">
        {label}
      </div>
    </button>
  );
}

function UserKycInspector({ submission, submitting, onClose, onApprove, onReject, onPreviewPhoto }) {
  const toast = useToast();
  const navigate = useNavigate();
  const meta = STATUS_META[submission.status] || STATUS_META.PENDING;

  const docSlots = [
    submission.hasPassportFront && { slot: 'front', label: 'Pasport / ID (Oldi)' },
    submission.hasPassportBack && { slot: 'back', label: 'Pasport / ID (Orqasi)' },
    submission.hasSelfie && { slot: 'selfie', label: 'Selfie (Hujjat bilan)' },
  ].filter(Boolean);

  return (
    <div className="flex flex-col">
      <div className="flex items-center justify-between px-4 pt-3.5 pb-2">
        <span className="text-[11.5px] font-bold uppercase tracking-wider text-text-secondary">
          Shaxsni tasdiqlash (KYC)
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

      <div className="px-4 pb-3 flex items-center gap-3">
        {submission.avatarUrl ? (
          <img
            src={submission.avatarUrl}
            alt=""
            className="w-13 h-13 rounded-full object-cover border border-line shrink-0"
          />
        ) : (
          <span className="w-13 h-13 rounded-full bg-primary/14 text-primary font-extrabold text-[17px] grid place-items-center shrink-0">
            {initialsOf(submission.fullName)}
          </span>
        )}
        <div className="min-w-0 flex-1">
          <div className="flex items-center gap-1.5">
            <span className="font-extrabold text-[15.5px] text-text truncate">{submission.fullName}</span>
            {submission.accountVerified && <BadgeCheck size={16} className="text-[#2563EB] shrink-0" />}
          </div>
          <div className="text-[11.5px] text-text-secondary tabular-nums">
            ID: #{submission.userId} · {submission.role === 'EMPLOYER' ? 'Ish beruvchi' : 'Ishchi'}
          </div>
          <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10.5px] font-bold mt-1.5 ${meta.pill}`}>
            <span className={`w-1.5 h-1.5 rounded-full ${meta.dot}`} />
            {meta.label}
          </span>
        </div>
      </div>

      <div className="p-4 border-t border-line space-y-3.5 text-[12.5px]">
        <div className="space-y-2">
          <div className="flex items-center justify-between gap-2">
            <span className="flex items-center gap-2 text-text-secondary">
              <Phone size={14} /> Telefon:
            </span>
            <button
              type="button"
              onClick={() =>
                navigator.clipboard?.writeText(submission.phone).then(() => toast.success('Telefon nusxalandi'), () => {})
              }
              className="bg-transparent border-0 p-0 font-semibold text-text cursor-pointer inline-flex items-center gap-1 tabular-nums"
            >
              {submission.phone} <Copy size={12} className="text-text-secondary" />
            </button>
          </div>
          <div className="flex items-center justify-between gap-2">
            <span className="flex items-center gap-2 text-text-secondary">
              <User size={14} /> Hujjat:
            </span>
            <strong className="text-text">
              {submission.documentType === 'PASSPORT' ? 'Pasport' : 'ID karta'}
              {submission.documentNumber ? ` (${submission.documentNumber})` : ''}
            </strong>
          </div>
          <div className="flex items-center justify-between gap-2">
            <span className="flex items-center gap-2 text-text-secondary">
              <MapPin size={14} /> Hudud:
            </span>
            <span className="text-text font-medium truncate">
              {[submission.regionName, submission.districtName].filter(Boolean).join(', ') || '—'}
            </span>
          </div>
          <div className="flex items-center justify-between gap-2">
            <span className="flex items-center gap-2 text-text-secondary">
              <Clock size={14} /> Yuborilgan:
            </span>
            <span className="text-text tabular-nums">{formatDateTimeUz(submission.submittedAt)}</span>
          </div>
        </div>

        <div>
          <div className="text-[12px] font-extrabold text-text mb-2">Yuklangan hujjatlar ({docSlots.length})</div>
          <div className="grid grid-cols-3 gap-2">
            {docSlots.map((d) => (
              <SecureKycImage
                key={d.slot}
                submissionId={submission.id}
                slot={d.slot}
                label={d.label}
                onOpen={(blobUrl) => onPreviewPhoto(blobUrl, `${submission.fullName} — ${d.label}`)}
              />
            ))}
          </div>
        </div>

        {submission.rejectionReason && (
          <div className="p-2.5 rounded-xl bg-rose-500/10 border border-rose-500/20 text-rose-700 dark:text-rose-300">
            <div className="text-[11px] font-bold mb-0.5">Rad etish sababi</div>
            <div className="text-[12px]">{submission.rejectionReason}</div>
          </div>
        )}

        <div className="pt-2 space-y-2 border-t border-line">
          {submission.status !== 'APPROVED' && (
            <button
              type="button"
              disabled={submitting}
              onClick={onApprove}
              className="w-full py-2.5 px-3 rounded-xl border-0 bg-[#2563EB] hover:bg-[#1D4ED8] text-white font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-2 font-sans"
            >
              <Check size={15} /> Tasdiqlash (KYC)
            </button>
          )}
          <div className="grid grid-cols-2 gap-2">
            {submission.status !== 'REJECTED' && (
              <button
                type="button"
                disabled={submitting}
                onClick={onReject}
                className="py-2 px-3 rounded-xl border border-rose-200 bg-rose-50 hover:bg-rose-100 text-rose-600 font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans"
              >
                <XCircle size={14} /> Rad etish
              </button>
            )}
            <button
              type="button"
              onClick={() => navigate('/users', { state: { search: submission.phone } })}
              className={`py-2 px-3 rounded-xl border border-line bg-bg hover:bg-surface text-text font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans ${
                submission.status === 'REJECTED' ? 'col-span-2' : ''
              }`}
            >
              <ExternalLink size={14} /> Profil
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
