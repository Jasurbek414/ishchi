import { useCallback, useEffect, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import {
  Ban,
  BarChart3,
  Briefcase,
  Check,
  CheckCircle2,
  Clock,
  Download,
  ExternalLink,
  FilterX,
  Hourglass,
  MapPin,
  MoreVertical,
  Pencil,
  Phone,
  Plus,
  Search,
  ShieldAlert,
  ShieldCheck,
  Star,
  Trash2,
  Users,
  Wallet,
  Wrench,
  X,
  XCircle,
} from 'lucide-react';
import { api, ApiError } from '../api/client.js';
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
  ACTIVE: {
    label: 'Faol',
    pill: 'bg-emerald-500/12 text-emerald-600 dark:text-emerald-400',
    dot: 'bg-emerald-500',
  },
  IN_PROGRESS: {
    label: 'Jarayonda',
    pill: 'bg-blue-500/12 text-blue-600 dark:text-blue-400',
    dot: 'bg-blue-500',
  },
  COMPLETED: {
    label: 'Bajarilgan',
    pill: 'bg-amber-500/12 text-amber-600 dark:text-amber-400',
    dot: 'bg-amber-500',
  },
  CANCELLED: {
    label: 'Bekor qilingan',
    pill: 'bg-rose-500/12 text-rose-600 dark:text-rose-400',
    dot: 'bg-rose-500',
  },
  EXPIRED: {
    label: 'Muddati tugagan',
    pill: 'bg-violet-500/12 text-violet-600 dark:text-violet-400',
    dot: 'bg-violet-500',
  },
};

const PAYMENT_TYPE_LABELS = { FIXED: 'Bir martalik', DAILY_RATE: 'Kunlik' };
const JOB_TYPE_LABELS = { DAILY: 'Bir kunlik', TEMPORARY: 'Vaqtinchalik', PERMANENT: 'Doimiy' };
const DURATION_UNIT_LABELS = { DAY: 'kun', WEEK: 'hafta', MONTH: 'oy' };
const APP_STATUS_LABELS = {
  INTERESTED: 'Qiziqish bildirdi',
  ACCEPTED: 'Qabul qilindi',
  REJECTED: 'Rad etildi',
  WITHDRAWN: 'Bekor qildi',
};

const fmt = (n) => Number(n ?? 0).toLocaleString('uz-UZ');

function formatPayment(job) {
  const numeric = Number(job?.payment ?? 0);
  if (!(numeric > 0)) return 'Kelishiladi';
  const amount = fmt(numeric);
  return job.paymentType === 'DAILY_RATE' ? `${amount} so'm/kun` : `${amount} so'm`;
}

export default function JobsPage() {
  const toast = useToast();
  const navigate = useNavigate();
  const location = useLocation();

  const [status, setStatus] = useState(location.state?.status || '');
  const [regionId, setRegionId] = useState('');
  const [professionId, setProfessionId] = useState('');
  const [blockedFilter, setBlockedFilter] = useState('');
  const [searchInput, setSearchInput] = useState(location.state?.search || '');
  const [search, setSearch] = useState(location.state?.search || '');
  const [page, setPage] = useState(0);
  const [pageSize, setPageSize] = useState(10);

  const [regions, setRegions] = useState([]);
  const [professions, setProfessions] = useState([]);
  const [stats, setStats] = useState(null);
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [busyId, setBusyId] = useState(null);

  const [selectedJob, setSelectedJob] = useState(null);
  const [editingJob, setEditingJob] = useState(null); // null | {} (new) | job object (edit)
  const [previewPhoto, setPreviewPhoto] = useState(null);

  useEffect(() => {
    if (location.state) {
      if (location.state.status !== undefined) setStatus(location.state.status || '');
      if (location.state.search !== undefined) {
        setSearchInput(location.state.search || '');
        setSearch(location.state.search || '');
      }
      setPage(0);
    }
  }, [location.state]);

  useEffect(() => {
    Promise.all([
      api.get('/api/regions').catch(() => []),
      api.get('/api/professions').catch(() => []),
    ]).then(([r, p]) => {
      setRegions(r || []);
      setProfessions(p || []);
    });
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
    api
      .get('/api/admin/jobs', {
        status: status || undefined,
        regionId: regionId || undefined,
        professionId: professionId || undefined,
        blocked: blockedFilter === 'true' ? true : blockedFilter === 'false' ? false : undefined,
        search: search || undefined,
        page,
        size: pageSize,
        sort: 'id,desc',
      })
      .then((res) => {
        setData(res);
        setSelectedJob((cur) => {
          if (cur) {
            const refreshed = res.content.find((j) => j.id === cur.id);
            if (refreshed) return refreshed;
          }
          if (typeof window !== 'undefined' && window.innerWidth >= 1280 && !cur) {
            return res.content[0] || null;
          }
          return cur;
        });
      })
      .catch((e) => setError(e instanceof ApiError ? e.message : "Yuklab bo'lmadi"))
      .finally(() => setLoading(false));
  }, [status, regionId, professionId, blockedFilter, search, page, pageSize]);

  useEffect(() => {
    load();
  }, [load]);

  async function toggleBlocked(job) {
    setBusyId(job.id);
    try {
      const updated = await api.patch(`/api/admin/jobs/${job.id}/blocked`, { blocked: !job.blocked });
      toast.success(updated.blocked ? 'Buyurtma bloklandi' : 'Buyurtma blokdan chiqarildi');
      load();
      loadStats();
    } catch (e) {
      toast.error(e instanceof ApiError ? e.message : "Amalni bajarib bo'lmadi");
    } finally {
      setBusyId(null);
    }
  }

  async function updateJobStatus(job, nextStatus) {
    setBusyId(job.id);
    try {
      await api.patch(`/api/admin/jobs/${job.id}/status`, { status: nextStatus });
      toast.success(`Buyurtma holati "${STATUS_META[nextStatus]?.label || nextStatus}" ga o'zgartirildi`);
      load();
      loadStats();
    } catch (e) {
      toast.error(e instanceof ApiError ? e.message : "Holatni o'zgartirib bo'lmadi");
    } finally {
      setBusyId(null);
    }
  }

  async function removeJob(job) {
    if (!window.confirm(`"#${job.id} — ${job.title}" buyurtmasini butunlay o'chirmoqchimisiz?`)) return;
    setBusyId(job.id);
    try {
      await api.del(`/api/admin/jobs/${job.id}`);
      toast.success("Buyurtma o'chirildi");
      if (selectedJob?.id === job.id) setSelectedJob(null);
      load();
      loadStats();
    } catch (e) {
      toast.error(e instanceof ApiError ? e.message : "O'chirib bo'lmadi");
    } finally {
      setBusyId(null);
    }
  }

  function handleExport() {
    if (!data?.content?.length) return toast.error("Eksport qilish uchun ma'lumot yo'q");
    exportCsv(
      'ishchi-buyurtmalar.csv',
      ['ID', 'Buyurtma nomi', 'Kasb', 'Hudud', 'Narx', 'Javoblar', 'Holat', 'Bloklangan', 'Sana'],
      data.content.map((j) => [
        j.id,
        j.title,
        j.professionName,
        `${j.regionName}, ${j.districtName}`,
        formatPayment(j),
        j.applicationsCount ?? 0,
        STATUS_META[j.status]?.label || j.status,
        j.blocked ? 'Ha' : "Yo'q",
        formatDateTimeUz(j.createdAt),
      ])
    );
    toast.success('Buyurtmalar CSV yuklandi');
  }

  const jobsByStatus = stats?.jobsByStatus || {};
  const hasFilters = status || regionId || professionId || blockedFilter || searchInput;

  return (
    <div className="space-y-4">
      <PageHeader
        title="Buyurtmalar"
        subtitle="Barcha buyurtmalarni kuzatish, boshqarish va moderatsiya qilish"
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
              onClick={() => navigate('/analytics')}
              className="btn bg-surface border border-line text-text hover:bg-bg inline-flex items-center gap-1.5"
            >
              <BarChart3 size={15} /> Hisobot
            </button>
            <button
              type="button"
              onClick={() => setEditingJob({})}
              className="btn btn-primary inline-flex items-center gap-1.5"
            >
              <Plus size={15} /> Yangi buyurtma
            </button>
          </>
        }
      />

      {/* 6 Compact Pastel KPI Cards matching mockup */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-2.5">
        <KpiCard
          compact
          icon={Briefcase}
          tone="blue"
          label="Jami buyurtmalar"
          value={stats ? fmt(stats.totalJobs) : '—'}
          active={!status}
          onClick={() => {
            setStatus('');
            setPage(0);
          }}
          sub={stats && <GrowthDelta pct={stats.jobsGrowthPct} />}
        />
        <KpiCard
          compact
          icon={Hourglass}
          tone="amber"
          label="Faol buyurtmalar"
          value={stats ? fmt(jobsByStatus.ACTIVE || 0) : '—'}
          active={status === 'ACTIVE'}
          onClick={() => {
            setStatus('ACTIVE');
            setPage(0);
          }}
        />
        <KpiCard
          compact
          icon={CheckCircle2}
          tone="emerald"
          label="Bajarilgan"
          value={stats ? fmt(jobsByStatus.COMPLETED || 0) : '—'}
          active={status === 'COMPLETED'}
          onClick={() => {
            setStatus('COMPLETED');
            setPage(0);
          }}
        />
        <KpiCard
          compact
          icon={XCircle}
          tone="rose"
          label="Bekor qilingan"
          value={stats ? fmt(jobsByStatus.CANCELLED || 0) : '—'}
          active={status === 'CANCELLED'}
          onClick={() => {
            setStatus('CANCELLED');
            setPage(0);
          }}
        />
        <KpiCard
          compact
          icon={Clock}
          tone="indigo"
          label="Jarayonda"
          value={stats ? fmt(jobsByStatus.IN_PROGRESS || 0) : '—'}
          active={status === 'IN_PROGRESS'}
          onClick={() => {
            setStatus('IN_PROGRESS');
            setPage(0);
          }}
        />
        <KpiCard
          compact
          icon={ShieldAlert}
          tone="slate"
          label="Muddati tugagan"
          value={stats ? fmt(jobsByStatus.EXPIRED || 0) : '—'}
          active={status === 'EXPIRED'}
          onClick={() => {
            setStatus('EXPIRED');
            setPage(0);
          }}
        />
      </div>

      {/* Main Split Workspace */}
      <div className="flex items-start gap-4">
        <div className="flex-1 min-w-0 space-y-3">
          <PillTabs
            value={status}
            onChange={(v) => {
              setStatus(v);
              setPage(0);
            }}
            tabs={[
              { value: '', label: 'Barchasi', count: stats?.totalJobs },
              { value: 'ACTIVE', label: 'Faol', count: jobsByStatus.ACTIVE },
              { value: 'IN_PROGRESS', label: 'Jarayonda', count: jobsByStatus.IN_PROGRESS },
              { value: 'COMPLETED', label: 'Bajarilgan', count: jobsByStatus.COMPLETED },
              { value: 'CANCELLED', label: 'Bekor qilingan', count: jobsByStatus.CANCELLED },
            ]}
          />

          <div className="card !p-0 overflow-hidden">
            {/* Filters */}
            <div className="flex flex-wrap items-center gap-2 p-3 border-b border-line bg-bg/40">
              <div className="relative flex-1 min-w-[200px]">
                <Search size={15} className="absolute left-3 top-1/2 -translate-y-1/2 text-text-secondary" />
                <input
                  type="text"
                  className="input w-full !pl-9 !py-1.5 text-[13px]"
                  placeholder="Buyurtma #ID, nomi, ish beruvchi yoki telefon..."
                  value={searchInput}
                  onChange={(e) => setSearchInput(e.target.value)}
                />
              </div>

              <select
                className="select !py-1.5 text-[12.5px] max-w-full"
                value={professionId}
                onChange={(e) => {
                  setProfessionId(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Kasb (barchasi)</option>
                {professions.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.name}
                  </option>
                ))}
              </select>

              <select
                className="select !py-1.5 text-[12.5px] max-w-full"
                value={regionId}
                onChange={(e) => {
                  setRegionId(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Viloyat</option>
                {regions.map((r) => (
                  <option key={r.id} value={r.id}>
                    {r.name}
                  </option>
                ))}
              </select>

              <select
                className="select !py-1.5 text-[12.5px]"
                value={blockedFilter}
                onChange={(e) => {
                  setBlockedFilter(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Moderatsiya</option>
                <option value="false">Ochiq</option>
                <option value="true">Bloklangan</option>
              </select>

              {hasFilters && (
                <button
                  type="button"
                  onClick={() => {
                    setStatus('');
                    setRegionId('');
                    setProfessionId('');
                    setBlockedFilter('');
                    setSearchInput('');
                    setSearch('');
                    setPage(0);
                  }}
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
                    <th className="py-2.5 px-3 text-left text-[11px] font-bold text-text-secondary">#</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Buyurtma nomi</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Kasb</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Hudud</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Narx</th>
                    <th className="py-2.5 px-2 text-center text-[11px] font-bold text-text-secondary">Javoblar</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Holat</th>
                    <th className="py-2.5 px-2.5 text-left text-[11px] font-bold text-text-secondary">Sana</th>
                    <th className="py-2.5 px-2 text-right text-[11px] font-bold text-text-secondary">Amallar</th>
                  </tr>
                </thead>
                <tbody className={loading ? 'opacity-60' : ''}>
                  {data?.content?.map((j) => {
                    const meta = STATUS_META[j.status] || STATUS_META.ACTIVE;
                    const isSelected = selectedJob?.id === j.id;
                    return (
                      <tr
                        key={j.id}
                        onClick={() => setSelectedJob(j)}
                        className={`border-b border-line last:border-b-0 cursor-pointer transition-colors hover:bg-primary/[0.04] ${
                          isSelected ? 'bg-primary/[0.07]' : ''
                        }`}
                      >
                        <td className="py-2.5 px-3 font-semibold text-text-secondary tabular-nums">#{j.id}</td>
                        <td className="py-2.5 px-2.5 font-bold text-text max-w-[200px] truncate" title={j.title}>
                          {j.title}
                        </td>
                        <td className="py-2.5 px-2.5">
                          <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-blue-500/12 text-blue-600 dark:text-blue-400">
                            <Wrench size={11} /> {j.professionName}
                          </span>
                        </td>
                        <td className="py-2.5 px-2.5 text-text-secondary max-w-[120px] truncate">
                          {j.regionName}
                        </td>
                        <td className="py-2.5 px-2.5 font-bold text-text whitespace-nowrap tabular-nums">
                          {formatPayment(j)}
                        </td>
                        <td className="py-2.5 px-2 text-center font-bold text-text tabular-nums">
                          {j.applicationsCount ?? 0}
                        </td>
                        <td className="py-2.5 px-2.5">
                          <div className="flex items-center gap-1 flex-wrap">
                            <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-bold ${meta.pill}`}>
                              <span className={`w-1.5 h-1.5 rounded-full ${meta.dot}`} />
                              {meta.label}
                            </span>
                            {j.blocked && (
                              <span className="px-1.5 py-0.5 rounded-full text-[10px] font-bold bg-rose-500/15 text-rose-600">
                                Blok
                              </span>
                            )}
                          </div>
                        </td>
                        <td className="py-2.5 px-2.5 text-text-secondary whitespace-nowrap tabular-nums">
                          {formatDateTimeUz(j.createdAt)}
                        </td>
                        <td className="py-2.5 px-2 text-right" onClick={(e) => e.stopPropagation()}>
                          <button
                            type="button"
                            disabled={busyId === j.id}
                            onClick={() => toggleBlocked(j)}
                            title={j.blocked ? 'Blokdan chiqarish' : 'Bloklash'}
                            className="p-1.5 rounded-lg border-0 bg-transparent hover:bg-bg text-text-secondary hover:text-text cursor-pointer"
                          >
                            <MoreVertical size={15} />
                          </button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile Card List (< 768px) */}
            <div className="md:hidden divide-y divide-line">
              {data?.content?.map((j) => {
                const meta = STATUS_META[j.status] || STATUS_META.ACTIVE;
                return (
                  <button
                    key={j.id}
                    type="button"
                    onClick={() => setSelectedJob(j)}
                    className="w-full p-3.5 bg-transparent border-0 text-left flex items-center justify-between gap-3 cursor-pointer"
                  >
                    <div className="min-w-0">
                      <div className="font-bold text-[13.5px] text-text truncate">
                        #{j.id} · {j.title}
                      </div>
                      <div className="text-[12px] text-text-secondary truncate">
                        {j.professionName} · {j.regionName}
                      </div>
                      <div className="text-[12px] font-bold text-text mt-0.5 tabular-nums">
                        {formatPayment(j)} · {j.applicationsCount ?? 0} javob
                      </div>
                    </div>
                    <span className={`px-2 py-0.5 rounded-full text-[11px] font-bold shrink-0 ${meta.pill}`}>
                      {meta.label}
                    </span>
                  </button>
                );
              })}
            </div>

            {data && data.content.length === 0 && !loading && (
              <div className="empty-state">Buyurtmalar topilmadi</div>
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

        {/* Right Split Job Inspector */}
        <InspectorPanel
          open={Boolean(selectedJob)}
          onClose={() => setSelectedJob(null)}
          title={selectedJob ? `#${selectedJob.id} — ${selectedJob.title}` : ''}
        >
          {selectedJob && (
            <JobInspector
              job={selectedJob}
              busy={busyId === selectedJob.id}
              onClose={() => setSelectedJob(null)}
              onEdit={() => setEditingJob(selectedJob)}
              onToggleBlocked={() => toggleBlocked(selectedJob)}
              onChangeStatus={(next) => updateJobStatus(selectedJob, next)}
              onDelete={() => removeJob(selectedJob)}
              onPreviewPhoto={(src, title) => setPreviewPhoto({ src, title })}
            />
          )}
        </InspectorPanel>
      </div>

      {editingJob !== null && (
        <JobFormModal
          job={editingJob}
          regions={regions}
          professions={professions}
          onClose={() => setEditingJob(null)}
          onSaved={(saved) => {
            setEditingJob(null);
            setSelectedJob(saved);
            load();
            loadStats();
          }}
        />
      )}

      <LightboxModal
        src={previewPhoto?.src}
        title={previewPhoto?.title}
        onClose={() => setPreviewPhoto(null)}
      />
    </div>
  );
}

function JobInspector({
  job,
  busy,
  onClose,
  onEdit,
  onToggleBlocked,
  onChangeStatus,
  onDelete,
  onPreviewPhoto,
}) {
  const navigate = useNavigate();
  const [tab, setTab] = useState('asosiy'); // asosiy | javoblar | moderatsiya
  const [applications, setApplications] = useState([]);
  const [loadingApps, setLoadingApps] = useState(false);

  useEffect(() => {
    setLoadingApps(true);
    api
      .get(`/api/admin/jobs/${job.id}/applications`)
      .then((res) => setApplications(res || []))
      .catch(() => setApplications([]))
      .finally(() => setLoadingApps(false));
  }, [job.id]);

  const meta = STATUS_META[job.status] || STATUS_META.ACTIVE;
  const durationText = job.durationValue
    ? `${job.durationValue} ${DURATION_UNIT_LABELS[job.durationUnit] || job.durationUnit}`
    : "Ko'rsatilmagan";

  return (
    <div className="flex flex-col">
      {/* Header */}
      <div className="flex items-start justify-between gap-2 px-4 pt-3.5 pb-2">
        <div className="min-w-0 flex-1">
          <div className="flex flex-wrap items-center gap-1.5">
            <span className="font-extrabold text-[15px] text-text leading-snug">
              #{job.id} — {job.title}
            </span>
          </div>
          <div className="flex flex-wrap items-center gap-1.5 mt-1.5">
            <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10.5px] font-bold ${meta.pill}`}>
              <span className={`w-1.5 h-1.5 rounded-full ${meta.dot}`} />
              {meta.label}
            </span>
            {job.blocked && (
              <span className="px-2 py-0.5 rounded-full text-[10.5px] font-bold bg-rose-500/12 text-rose-600">
                Bloklangan
              </span>
            )}
          </div>
        </div>
        <button
          type="button"
          onClick={onClose}
          aria-label="Yopish"
          className="w-7 h-7 rounded-lg bg-bg border-0 text-text-secondary hover:text-text cursor-pointer grid place-items-center shrink-0"
        >
          <X size={15} />
        </button>
      </div>

      {/* Employer Row */}
      <div className="px-4 pb-3 flex items-center justify-between gap-2 text-[12.5px]">
        <button
          type="button"
          onClick={() => navigate('/users', { state: { search: job.employerPhone } })}
          className="bg-transparent border-0 p-0 text-left cursor-pointer flex items-center gap-2 min-w-0 font-sans"
        >
          <span className="w-8 h-8 rounded-full bg-primary/14 text-primary font-bold text-[12px] grid place-items-center shrink-0">
            {(job.employerName || 'I')[0].toUpperCase()}
          </span>
          <div className="min-w-0">
            <div className="font-bold text-text truncate flex items-center gap-1">
              {job.employerName} <ExternalLink size={11} className="text-text-secondary" />
            </div>
            <div className="text-[11px] text-text-secondary tabular-nums">
              {job.employerPhone} · {formatDateTimeUz(job.createdAt)}
            </div>
          </div>
        </button>
      </div>

      {/* Inspector Tabs */}
      <div className="flex border-b border-line px-4 gap-4">
        {[
          { key: 'asosiy', label: "Asosiy ma'lumot" },
          { key: 'javoblar', label: `Javoblar (${applications.length || job.applicationsCount || 0})` },
          { key: 'moderatsiya', label: 'Moderatsiya' },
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
        {tab === 'asosiy' && (
          <>
            <div className="space-y-2 text-[12.5px]">
              <InfoItem icon={Wrench} label="Kasb" value={job.professionName} />
              <InfoItem icon={MapPin} label="Manzil" value={`${job.regionName}, ${job.districtName}`} />
              <InfoItem
                icon={Wallet}
                label="Byudjet"
                value={`${formatPayment(job)} (${PAYMENT_TYPE_LABELS[job.paymentType] || job.paymentType})`}
              />
              <InfoItem icon={Briefcase} label="Ish turi" value={JOB_TYPE_LABELS[job.jobType] || job.jobType} />
              <InfoItem icon={Clock} label="Davomiyligi" value={durationText} />
              <InfoItem icon={Users} label="Kerakli ishchilar" value={`${job.workersNeeded || 1} nafar`} />
              {job.description && (
                <div className="pt-1">
                  <div className="text-text-secondary text-[11.5px] mb-1">Tavsif:</div>
                  <p className="m-0 p-2.5 rounded-xl bg-bg border border-line/70 text-[12.5px] leading-relaxed text-text whitespace-pre-line">
                    {job.description}
                  </p>
                </div>
              )}
            </div>

            {job.images?.length > 0 && (
              <div>
                <div className="text-[12px] font-extrabold text-text mb-2">
                  Rasmlar ({job.images.length})
                </div>
                <div className="grid grid-cols-3 gap-2">
                  {job.images.slice(0, 3).map((url, idx) => (
                    <button
                      key={url}
                      type="button"
                      onClick={() => onPreviewPhoto(url, `#${job.id} — Rasm ${idx + 1}`)}
                      className="relative rounded-xl overflow-hidden border border-line p-0 bg-bg cursor-pointer"
                    >
                      <img src={url} alt="" className="w-full h-18 object-cover block" />
                      {idx === 2 && job.images.length > 3 && (
                        <span className="absolute inset-0 bg-black/55 text-white font-extrabold text-[14px] grid place-items-center">
                          +{job.images.length - 3}
                        </span>
                      )}
                    </button>
                  ))}
                </div>
              </div>
            )}

            {/* Preview Applicants */}
            <div>
              <div className="flex items-center justify-between mb-2">
                <span className="text-[12px] font-extrabold text-text">
                  Javob bergan ustalar ({applications.length})
                </span>
                {applications.length > 0 && (
                  <button
                    type="button"
                    onClick={() => setTab('javoblar')}
                    className="bg-transparent border-0 p-0 text-[11.5px] font-bold text-[#2563EB] cursor-pointer"
                  >
                    Barchasini ko&apos;rish →
                  </button>
                )}
              </div>
              {loadingApps ? (
                <div className="text-[12px] text-text-secondary">Yuklanmoqda...</div>
              ) : applications.length === 0 ? (
                <div className="p-3 rounded-xl bg-bg border border-line text-[12px] text-text-secondary text-center">
                  Hozircha ustalar javob bermagan
                </div>
              ) : (
                <div className="space-y-1.5">
                  {applications.slice(0, 2).map((app) => (
                    <ApplicantRow
                      key={app.applicationId}
                      app={app}
                      onOpen={() => navigate('/users', { state: { search: app.workerPhone } })}
                    />
                  ))}
                </div>
              )}
            </div>
          </>
        )}

        {tab === 'javoblar' && (
          <div className="space-y-2">
            {loadingApps && <div className="text-[12.5px] text-text-secondary">Yuklanmoqda...</div>}
            {!loadingApps && applications.length === 0 && (
              <div className="text-center py-6 text-[12.5px] text-text-secondary">
                Ushbu buyurtmaga hali javob berilmagan
              </div>
            )}
            {applications.map((app) => (
              <ApplicantRow
                key={app.applicationId}
                app={app}
                onOpen={() => navigate('/users', { state: { search: app.workerPhone } })}
              />
            ))}
          </div>
        )}

        {tab === 'moderatsiya' && (
          <div className="space-y-3">
            <div>
              <div className="text-[12px] font-bold text-text-secondary mb-1.5">Holatni o&apos;zgartirish</div>
              <div className="flex flex-wrap gap-1.5">
                {['ACTIVE', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED'].map((st) => (
                  <button
                    key={st}
                    type="button"
                    disabled={busy || job.status === st}
                    onClick={() => onChangeStatus(st)}
                    className={`px-2.5 py-1.5 rounded-lg border text-[12px] font-bold cursor-pointer font-sans ${
                      job.status === st
                        ? 'bg-[#2563EB] text-white border-[#2563EB]'
                        : 'bg-bg text-text border-line hover:border-primary'
                    }`}
                  >
                    {STATUS_META[st].label}
                  </button>
                ))}
              </div>
            </div>

            {job.latitude != null && job.longitude != null && (
              <div className="p-2.5 rounded-xl bg-bg border border-line text-[12px]">
                <span className="text-text-secondary">Koordinatalar: </span>
                <strong>
                  {job.latitude.toFixed(5)}, {job.longitude.toFixed(5)}
                </strong>
              </div>
            )}

            <button
              type="button"
              disabled={busy}
              onClick={onDelete}
              className="w-full py-2.5 px-3 rounded-xl border border-rose-200 bg-rose-50 hover:bg-rose-100 text-rose-600 font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans"
            >
              <Trash2 size={14} /> Buyurtmani butunlay o&apos;chirish
            </button>
          </div>
        )}

        {/* Bottom Sticky Action Row */}
        <div className="pt-2 border-t border-line grid grid-cols-2 gap-2">
          <button
            type="button"
            disabled={busy}
            onClick={onEdit}
            className="col-span-2 py-2 px-3 rounded-xl border border-line bg-surface hover:bg-bg text-text font-bold text-[12px] cursor-pointer flex items-center justify-center gap-1.5 font-sans"
          >
            <Pencil size={14} /> Ma&apos;lumotlarni tahrirlash
          </button>
          <button
            type="button"
            disabled={busy}
            onClick={onToggleBlocked}
            className="py-2 px-3 rounded-xl border border-line bg-bg hover:bg-surface text-text font-bold text-[12px] cursor-pointer flex items-center justify-center gap-1.5 font-sans"
          >
            <Ban size={14} /> {job.blocked ? 'Blokdan ochish' : 'Bloklash'}
          </button>
          <button
            type="button"
            disabled={busy || job.status === 'CANCELLED'}
            onClick={() => onChangeStatus('CANCELLED')}
            className="py-2 px-3 rounded-xl border border-rose-200 bg-rose-50 hover:bg-rose-100 text-rose-600 font-bold text-[12px] cursor-pointer flex items-center justify-center gap-1.5 font-sans disabled:opacity-45"
          >
            <XCircle size={14} /> Bekor qilish
          </button>
          <button
            type="button"
            disabled={busy || job.status === 'COMPLETED'}
            onClick={() => onChangeStatus('COMPLETED')}
            className="col-span-2 py-2.5 px-3 rounded-xl border-0 bg-[#2563EB] hover:bg-[#1D4ED8] text-white font-bold text-[12.5px] cursor-pointer flex items-center justify-center gap-1.5 font-sans disabled:opacity-50"
          >
            <Check size={15} /> Bajarilgan deb belgilash
          </button>
        </div>
      </div>
    </div>
  );
}

function InfoItem({ icon: Icon, label, value }) {
  return (
    <div className="flex items-start justify-between gap-2">
      <span className="flex items-center gap-1.5 text-text-secondary shrink-0">
        <Icon size={14} /> {label}:
      </span>
      <span className="font-semibold text-text text-right">{value || '—'}</span>
    </div>
  );
}

function JobFormModal({ job, regions, professions, onClose, onSaved }) {
  const toast = useToast();
  const isNew = !job?.id;
  const [title, setTitle] = useState(job?.title || '');
  const [description, setDescription] = useState(job?.description || '');
  const [professionId, setProfessionId] = useState(String(job?.professionId || professions[0]?.id || ''));
  const [regionId, setRegionId] = useState(String(job?.regionId || regions[0]?.id || ''));
  const [districtId, setDistrictId] = useState(String(job?.districtId || ''));
  const [districts, setDistricts] = useState([]);
  const [payment, setPayment] = useState(String(job?.payment ?? ''));
  const [paymentType, setPaymentType] = useState(job?.paymentType || 'FIXED');
  const [jobType, setJobType] = useState(job?.jobType || 'DAILY');
  const [workersNeeded, setWorkersNeeded] = useState(String(job?.workersNeeded ?? 1));
  const [urgent, setUrgent] = useState(Boolean(job?.urgent));
  const [employerPhone, setEmployerPhone] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);

  useEffect(() => {
    if (!regionId) {
      setDistricts([]);
      setDistrictId('');
      return;
    }
    api
      .get(`/api/regions/${regionId}/districts`)
      .then((list) => {
        const items = list || [];
        setDistricts(items);
        setDistrictId((cur) => (items.some((d) => String(d.id) === String(cur)) ? cur : String(items[0]?.id || '')));
      })
      .catch(() => setDistricts([]));
  }, [regionId]);

  async function submit(e) {
    e.preventDefault();
    setError(null);
    const numPayment = Number(payment);
    if (!title.trim() || !description.trim()) {
      setError("Buyurtma nomi va tavsifini kiriting");
      return;
    }
    if (!professionId || !regionId || !districtId) {
      setError("Kasb, viloyat va tumanni tanlang");
      return;
    }
    if (!(numPayment > 0)) {
      setError("Narx 0 dan katta bo'lishi kerak");
      return;
    }
    setBusy(true);
    try {
      const payload = {
        title: title.trim(),
        description: description.trim(),
        professionId: Number(professionId),
        regionId: Number(regionId),
        districtId: Number(districtId),
        payment: numPayment,
        paymentType,
        jobType,
        workersNeeded: Math.max(1, Number(workersNeeded) || 1),
        urgent,
      };
      let saved;
      if (isNew) {
        if (employerPhone.trim()) payload.employerPhone = employerPhone.trim();
        saved = await api.post('/api/admin/jobs', payload);
        toast.success('Yangi buyurtma yaratildi');
      } else {
        saved = await api.patch(`/api/admin/jobs/${job.id}`, payload);
        toast.success('Buyurtma yangilandi');
      }
      onSaved(saved);
    } catch (err) {
      setError(err instanceof ApiError ? err.message : "Saqlab bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal onClose={onClose} title={isNew ? 'Yangi buyurtma yaratish' : `Buyurtmani tahrirlash #${job.id}`}>
      <form onSubmit={submit} className="space-y-3 max-h-[75vh] overflow-y-auto pr-1">
        {isNew && (
          <div className="field">
            <label>Ish beruvchi telefoni (ixtiyoriy — bo&apos;sh qolsa platforma nomidan joylanadi)</label>
            <input
              type="text"
              value={employerPhone}
              onChange={(e) => setEmployerPhone(e.target.value)}
              placeholder="+998901234567"
            />
          </div>
        )}
        <div className="field">
          <label>Buyurtma nomi *</label>
          <input type="text" value={title} onChange={(e) => setTitle(e.target.value)} required />
        </div>
        <div className="field">
          <label>Tavsif *</label>
          <textarea rows={3} value={description} onChange={(e) => setDescription(e.target.value)} required />
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div className="field">
            <label>Kasb *</label>
            <select value={professionId} onChange={(e) => setProfessionId(e.target.value)} required>
              <option value="">Tanlang</option>
              {professions.map((p) => (
                <option key={p.id} value={p.id}>{p.name}</option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>Kerakli ishchilar soni</label>
            <input type="number" min="1" value={workersNeeded} onChange={(e) => setWorkersNeeded(e.target.value)} />
          </div>
          <div className="field">
            <label>Viloyat *</label>
            <select value={regionId} onChange={(e) => { setRegionId(e.target.value); setDistrictId(''); }} required>
              <option value="">Tanlang</option>
              {regions.map((r) => (
                <option key={r.id} value={r.id}>{r.name}</option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>Tuman / shahar *</label>
            <select value={districtId} onChange={(e) => setDistrictId(e.target.value)} required>
              <option value="">Tanlang</option>
              {districts.map((d) => (
                <option key={d.id} value={d.id}>{d.name}</option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>To&apos;lov (so&apos;m) *</label>
            <input type="number" min="1" value={payment} onChange={(e) => setPayment(e.target.value)} required />
          </div>
          <div className="field">
            <label>To&apos;lov turi</label>
            <select value={paymentType} onChange={(e) => setPaymentType(e.target.value)}>
              <option value="FIXED">Bir martalik</option>
              <option value="DAILY_RATE">Kunlik</option>
            </select>
          </div>
          <div className="field sm:col-span-2">
            <label>Ish turi</label>
            <select value={jobType} onChange={(e) => setJobType(e.target.value)}>
              <option value="DAILY">Bir kunlik</option>
              <option value="TEMPORARY">Vaqtinchalik</option>
              <option value="PERMANENT">Doimiy</option>
            </select>
          </div>
        </div>
        <div className="field field-checkbox">
          <input type="checkbox" id="job-urgent" checked={urgent} onChange={(e) => setUrgent(e.target.checked)} />
          <label htmlFor="job-urgent" className="m-0">Shoshilinch (bugunga kerak)</label>
        </div>
        {error && <div className="error-text">{error}</div>}
        <div className="modal-actions">
          <button type="button" className="btn btn-outline" onClick={onClose}>Bekor qilish</button>
          <button type="submit" className="btn btn-primary" disabled={busy}>
            {busy ? 'Saqlanmoqda...' : 'Saqlash'}
          </button>
        </div>
      </form>
    </Modal>
  );
}

function ApplicantRow({ app, onOpen }) {
  return (
    <button
      type="button"
      onClick={onOpen}
      className="w-full p-2.5 rounded-xl bg-bg border border-line/80 hover:border-primary/40 flex items-center justify-between gap-2 text-left cursor-pointer font-sans"
    >
      <div className="flex items-center gap-2.5 min-w-0">
        {app.workerAvatarUrl ? (
          <img src={app.workerAvatarUrl} alt="" className="w-8 h-8 rounded-full object-cover shrink-0 border border-line" />
        ) : (
          <span className="w-8 h-8 rounded-full bg-primary/14 text-primary font-bold text-[11.5px] grid place-items-center shrink-0">
            {(app.workerName || 'U')[0].toUpperCase()}
          </span>
        )}
        <div className="min-w-0">
          <div className="flex items-center gap-1 text-[12.5px] font-bold text-text truncate">
            <span className="truncate">{app.workerName}</span>
            {app.verified && <ShieldCheck size={13} className="text-[#2563EB] shrink-0" />}
          </div>
          <div className="flex items-center gap-2 text-[11px] text-text-secondary">
            {app.ratingCount > 0 && (
              <span className="inline-flex items-center gap-0.5 text-amber-500 font-bold">
                <Star size={11} fill="currentColor" /> {app.ratingAverage?.toFixed(1)}
              </span>
            )}
            <span className="truncate">{app.regionName || app.workerPhone}</span>
          </div>
        </div>
      </div>
      <span className="px-2 py-0.5 rounded-lg bg-surface border border-line text-[10.5px] font-semibold text-text shrink-0">
        {APP_STATUS_LABELS[app.status] || app.status}
      </span>
    </button>
  );
}
