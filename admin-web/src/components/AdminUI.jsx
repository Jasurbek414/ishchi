import { useEffect } from 'react';
import { ChevronLeft, ChevronRight, X } from 'lucide-react';

const KPI_TONES = {
  blue: {
    card: 'border-[#DBEAFE] dark:border-blue-800/40 from-[#EFF6FF] to-[#F8FAFF] dark:from-blue-950/40 dark:to-surface',
    icon: 'bg-[#DBEAFE] dark:bg-blue-500/20 text-[#2563EB]',
  },
  amber: {
    card: 'border-[#FEF3C7] dark:border-amber-800/40 from-[#FFFBEB] to-[#FFFDF5] dark:from-amber-950/35 dark:to-surface',
    icon: 'bg-[#FEF3C7] dark:bg-amber-500/20 text-[#D97706]',
  },
  indigo: {
    card: 'border-[#E0E7FF] dark:border-indigo-800/40 from-[#F5F3FF] to-[#FAF9FF] dark:from-indigo-950/35 dark:to-surface',
    icon: 'bg-[#E0E7FF] dark:bg-indigo-500/20 text-[#4F46E5]',
  },
  emerald: {
    card: 'border-[#D1FAE5] dark:border-emerald-800/40 from-[#ECFDF5] to-[#F6FEF9] dark:from-emerald-950/35 dark:to-surface',
    icon: 'bg-[#D1FAE5] dark:bg-emerald-500/20 text-[#059669]',
  },
  rose: {
    card: 'border-[#FFE4E6] dark:border-rose-800/40 from-[#FFF1F2] to-[#FFF8F9] dark:from-rose-950/35 dark:to-surface',
    icon: 'bg-[#FFE4E6] dark:bg-rose-500/20 text-[#E11D48]',
  },
  slate: {
    card: 'border-[#E2E8F0] dark:border-slate-700/60 from-[#F8FAFC] to-[#FFFFFF] dark:from-slate-800/40 dark:to-surface',
    icon: 'bg-[#E2E8F0] dark:bg-slate-700/50 text-[#475569] dark:text-slate-300',
  },
};

export function PageHeader({ title, subtitle, badge, actions }) {
  return (
    <div className="flex flex-wrap items-start sm:items-center justify-between gap-3">
      <div className="min-w-0">
        <div className="flex flex-wrap items-center gap-2.5">
          <h1 className="m-0 text-[22px] sm:text-[24px] font-extrabold text-text tracking-tight leading-tight">
            {title}
          </h1>
          {badge}
        </div>
        {subtitle && (
          <p className="mt-1 mb-0 text-[13px] sm:text-[13.5px] text-text-secondary">
            {subtitle}
          </p>
        )}
      </div>
      {actions && <div className="flex flex-wrap items-center gap-2 shrink-0">{actions}</div>}
    </div>
  );
}

export function KpiCard({ icon: Icon, label, value, sub, tone = 'blue', active = false, compact = false, onClick }) {
  const palette = KPI_TONES[tone] || KPI_TONES.blue;
  const Comp = onClick ? 'button' : 'div';
  return (
    <Comp
      type={onClick ? 'button' : undefined}
      onClick={onClick}
      className={[
        'appearance-none font-sans text-left rounded-2xl border bg-gradient-to-br transition-all min-w-0',
        compact ? 'p-3' : 'p-3.5 xl:p-4',
        palette.card,
        onClick ? 'cursor-pointer hover:shadow-md' : '',
        active ? 'ring-2 ring-primary/40 shadow-sm' : '',
      ].join(' ')}
    >
      <div className={`flex items-center ${compact ? 'gap-2.5' : 'gap-3'}`}>
        {Icon && (
          <div
            className={`${compact ? 'w-9 h-9 rounded-xl' : 'w-11 h-11 rounded-xl'} ${palette.icon} flex items-center justify-center shrink-0`}
          >
            <Icon size={compact ? 18 : 20} />
          </div>
        )}
        <div className="min-w-0 flex-1">
          <div className="text-[11.5px] sm:text-[12px] font-semibold text-text-secondary truncate">
            {label}
          </div>
          <div
            className={`${
              compact ? 'text-[18px] sm:text-[20px]' : 'text-[20px] xl:text-[24px]'
            } font-extrabold text-text leading-tight mt-0.5 tabular-nums truncate`}
          >
            {value}
          </div>
          {sub && <div className="text-[11px] sm:text-[11.5px] font-semibold mt-0.5 truncate">{sub}</div>}
        </div>
      </div>
    </Comp>
  );
}

export function PillTabs({ tabs, value, onChange }) {
  return (
    <div
      role="tablist"
      className="flex max-w-full overflow-x-auto p-1 rounded-xl bg-surface border border-line gap-1"
    >
      {tabs.map((tab) => {
        const selected = tab.value === value;
        return (
          <button
            key={String(tab.value)}
            type="button"
            role="tab"
            aria-selected={selected}
            onClick={() => onChange(tab.value)}
            className={[
              'shrink-0 whitespace-nowrap border-0 px-3.5 py-1.5 rounded-lg text-[12.5px] sm:text-[13px] font-semibold cursor-pointer transition-all font-sans flex items-center gap-1.5',
              selected
                ? 'bg-[#2563EB] text-white shadow-[0_4px_12px_rgba(37,99,235,0.28)]'
                : 'bg-transparent text-text-secondary hover:bg-bg hover:text-text',
            ].join(' ')}
          >
            <span>{tab.label}</span>
            {tab.count != null && (
              <span
                className={`text-[11px] font-bold px-1.5 py-0.2 rounded-full tabular-nums ${
                  selected ? 'bg-white/20 text-white' : 'bg-bg text-text-secondary'
                }`}
              >
                {Number(tab.count).toLocaleString('uz-UZ')}
              </span>
            )}
          </button>
        );
      })}
    </div>
  );
}

/**
 * Responsive detail inspector: splits cleanly as a right column on xl screens (1280px+),
 * and turns into a sleek right slide-over drawer on laptops/tablets/phones so tables never squash.
 */
export function InspectorPanel({ open, onClose, title, children }) {
  useEffect(() => {
    if (!open) return;
    const esc = (e) => e.key === 'Escape' && onClose?.();
    document.addEventListener('keydown', esc);
    return () => document.removeEventListener('keydown', esc);
  }, [open, onClose]);

  if (!open) return null;

  return (
    <>
      {/* Desktop Split Column (1280px+) */}
      <aside
        aria-label={title || 'Tafsilotlar'}
        className="hidden xl:flex flex-col w-[355px] 2xl:w-[390px] shrink-0 bg-surface border border-line rounded-2xl shadow-sm overflow-hidden self-start sticky top-0 max-h-[calc(100dvh-110px)]"
      >
        <div className="flex-1 overflow-y-auto">{children}</div>
      </aside>

      {/* Tablet & Mobile Overlay Slide-Over (< 1280px) */}
      <div
        className="fixed inset-0 z-[90] flex justify-end xl:hidden"
        role="dialog"
        aria-modal="true"
        aria-label={title || 'Tafsilotlar'}
      >
        <div className="fixed inset-0 bg-black/40" onClick={onClose} />
        <aside className="relative h-full w-full max-w-[420px] bg-surface shadow-2xl overflow-y-auto z-10">
          {children}
        </aside>
      </div>
    </>
  );
}

export function DataPagination({ page, pageSize, totalElements, totalPages, onPageChange, onPageSizeChange }) {
  if (!totalElements && totalElements !== 0) return null;
  const maxPages = Math.max(1, totalPages || 1);

  const visiblePages = [];
  if (maxPages <= 7) {
    for (let i = 0; i < maxPages; i++) visiblePages.push(i);
  } else {
    visiblePages.push(0);
    if (page > 2) visiblePages.push('ellipsis-l');
    const start = Math.max(1, page - 1);
    const end = Math.min(maxPages - 2, page + 1);
    for (let i = start; i <= end; i++) visiblePages.push(i);
    if (page < maxPages - 3) visiblePages.push('ellipsis-r');
    visiblePages.push(maxPages - 1);
  }

  return (
    <div className="flex flex-wrap items-center justify-between gap-3 px-4 py-3 border-t border-line bg-surface text-[12.5px]">
      <div className="text-text-secondary font-medium tabular-nums">
        Jami: <strong className="text-text">{Number(totalElements).toLocaleString('uz-UZ')}</strong> ta
      </div>

      {maxPages > 1 && (
        <div className="flex items-center gap-1 flex-wrap">
          <button
            type="button"
            disabled={page === 0}
            onClick={() => onPageChange(page - 1)}
            className="w-8 h-8 rounded-lg border border-line bg-surface text-text disabled:opacity-40 cursor-pointer grid place-items-center"
            aria-label="Oldingi"
          >
            <ChevronLeft size={15} />
          </button>
          {visiblePages.map((p, idx) =>
            typeof p === 'string' ? (
              <span key={`${p}-${idx}`} className="px-1.5 text-text-secondary">
                …
              </span>
            ) : (
              <button
                key={p}
                type="button"
                onClick={() => onPageChange(p)}
                className={[
                  'min-w-[32px] h-8 px-2 rounded-lg border text-[12.5px] font-bold cursor-pointer tabular-nums',
                  p === page
                    ? 'bg-[#2563EB] text-white border-[#2563EB]'
                    : 'bg-surface text-text border-line hover:bg-bg',
                ].join(' ')}
              >
                {p + 1}
              </button>
            )
          )}
          <button
            type="button"
            disabled={page >= maxPages - 1}
            onClick={() => onPageChange(page + 1)}
            className="w-8 h-8 rounded-lg border border-line bg-surface text-text disabled:opacity-40 cursor-pointer grid place-items-center"
            aria-label="Keyingi"
          >
            <ChevronRight size={15} />
          </button>
        </div>
      )}

      {onPageSizeChange && (
        <div className="flex items-center gap-2 text-text-secondary">
          <span>Har sahifada:</span>
          <select
            className="select !py-1 !px-2 text-[12.5px]"
            value={pageSize}
            onChange={(e) => onPageSizeChange(Number(e.target.value))}
          >
            {[10, 20, 50].map((s) => (
              <option key={s} value={s}>
                {s}
              </option>
            ))}
          </select>
        </div>
      )}
    </div>
  );
}

export function LightboxModal({ src, title, onClose }) {
  useEffect(() => {
    if (!src) return;
    const esc = (e) => e.key === 'Escape' && onClose();
    document.addEventListener('keydown', esc);
    return () => document.removeEventListener('keydown', esc);
  }, [src, onClose]);

  if (!src) return null;

  return (
    <div
      className="fixed inset-0 z-[120] bg-black/80 backdrop-blur-xs flex items-center justify-center p-4"
      onClick={onClose}
    >
      <div
        className="relative max-w-4xl w-full bg-surface border border-line rounded-2xl overflow-hidden shadow-2xl"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex items-center justify-between px-4 py-3 border-b border-line">
          <strong className="text-[14px] text-text truncate">{title || "Rasm ko'rinishi"}</strong>
          <button
            type="button"
            onClick={onClose}
            className="w-8 h-8 rounded-lg bg-bg border border-line text-text cursor-pointer grid place-items-center"
          >
            <X size={16} />
          </button>
        </div>
        <div className="bg-black/90 flex items-center justify-center p-4 max-h-[82dvh] overflow-auto">
          <img src={src} alt={title || ''} className="max-w-full max-h-[75dvh] object-contain rounded-lg" />
        </div>
      </div>
    </div>
  );
}

export function formatShortDateUz(iso) {
  if (!iso) return '—';
  return new Date(iso).toLocaleDateString('uz-UZ', { day: '2-digit', month: '2-digit', year: 'numeric' });
}

export function formatDateTimeUz(iso) {
  if (!iso) return '—';
  return new Date(iso).toLocaleString('uz-UZ', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
}

export function formatRelativeUz(iso) {
  if (!iso) return '—';
  const diffMin = Math.max(0, Math.floor((Date.now() - new Date(iso).getTime()) / 60000));
  if (diffMin < 1) return 'Hozirgina';
  if (diffMin < 60) return `${diffMin} daq oldin`;
  const hrs = Math.floor(diffMin / 60);
  if (hrs < 24) return `${hrs} soat oldin`;
  const days = Math.floor(hrs / 24);
  if (days === 1) return 'Kecha';
  if (days < 30) return `${days} kun oldin`;
  return formatShortDateUz(iso);
}

export function GrowthDelta({ pct, suffix }) {
  if (pct == null) return null;
  const n = Number(pct);
  const cls =
    n > 0
      ? 'text-emerald-600 dark:text-emerald-400'
      : n < 0
        ? 'text-rose-600 dark:text-rose-400'
        : 'text-text-secondary';
  const text = n > 0 ? `+${n}%` : `${n}%`;
  return (
    <span className={cls}>
      {text}
      {suffix ? ` ${suffix}` : ''}
    </span>
  );
}
