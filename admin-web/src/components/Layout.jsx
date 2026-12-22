import { useEffect, useRef, useState } from 'react';
import { NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { useAuth } from '../auth/AuthContext.jsx';
import { api } from '../api/client.js';
import {
  BarChart3,
  Bell,
  Briefcase,
  ChevronDown,
  FileCheck,
  Flag,
  Headphones,
  HelpCircle,
  Home,
  Image,
  LayoutDashboard,
  LogOut,
  Map,
  Megaphone,
  Menu,
  MessageSquare,
  Newspaper,
  Search,
  Send,
  Settings,
  Star,
  Tags,
  Users,
  Wallet,
  X,
} from 'lucide-react';
import ThemeToggle from './ThemeToggle.jsx';

export default function Layout() {
  const { logout, isOperator } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const searchRef = useRef(null);

  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [liveCounts, setLiveCounts] = useState(null);

  const [query, setQuery] = useState('');
  const [searching, setSearching] = useState(false);
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchResults, setSearchResults] = useState({ users: [], jobs: [] });

  const [alertsOpen, setAlertsOpen] = useState(false);
  const [profileMenuOpen, setProfileMenuOpen] = useState(false);

  useEffect(() => {
    let active = true;
    const fetchCounts = () => {
      api.get('/api/admin/stats', { days: 30 })
        .then((data) => {
          if (active) setLiveCounts(data);
        })
        .catch(() => {});
    };
    fetchCounts();
    const timer = setInterval(fetchCounts, 45000);
    return () => {
      active = false;
      clearInterval(timer);
    };
  }, []);

  useEffect(() => {
    function onKeyDown(e) {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        searchRef.current?.focus();
        setSearchOpen(true);
      } else if (e.key === 'Escape') {
        setSearchOpen(false);
        setAlertsOpen(false);
        setProfileMenuOpen(false);
      }
    }
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, []);

  useEffect(() => {
    const trimmed = query.trim();
    if (trimmed.length < 2 || isOperator) {
      setSearchResults({ users: [], jobs: [] });
      setSearching(false);
      return;
    }
    setSearching(true);
    const t = setTimeout(() => {
      Promise.all([
        api.get('/api/admin/users', { search: trimmed, page: 0, size: 4, sort: 'id,desc' }).catch(() => ({ content: [] })),
        api.get('/api/admin/jobs', { search: trimmed, page: 0, size: 4, sort: 'id,desc' }).catch(() => ({ content: [] })),
      ]).then(([uRes, jRes]) => {
        setSearchResults({
          users: uRes?.content || [],
          jobs: jRes?.content || [],
        });
        setSearching(false);
      });
    }, 280);
    return () => clearTimeout(t);
  }, [query, isOperator]);

  const kycPending = liveCounts?.kycPendingCount ?? liveCounts?.unverifiedWorkers ?? 0;
  const kycCount = kycPending + (liveCounts?.pendingContracts || 0);
  const ticketCount = liveCounts?.openTickets || 0;
  const feedbackCount = liveCounts?.pendingFeedback || 0;
  const reportCount = liveCounts?.openReports || 0;
  const totalAlertCount = kycCount + ticketCount + feedbackCount + reportCount;

  const ADMIN_NAV_ITEMS = [
    { to: '/', label: 'Boshqaruv paneli', icon: LayoutDashboard, end: true },
    { to: '/users', label: 'Foydalanuvchilar', icon: Users },
    {
      to: '/emergency',
      label: 'Ustalar va KYC',
      icon: FileCheck,
      badge: kycCount > 0 ? kycCount : null,
      badgeTone: 'muted',
    },
    { to: '/jobs', label: 'Buyurtmalar', icon: Briefcase },
    {
      to: '/call-center',
      label: 'Call-Center (1055)',
      icon: Headphones,
      badge: ticketCount > 0 ? ticketCount : null,
      badgeTone: 'danger',
    },
    {
      to: '/wallet',
      label: 'Moliya va balanslar',
      icon: Wallet,
      isMatch: () => location.pathname === '/wallet' && location.search !== '?tab=stars',
    },
    {
      to: '/wallet?tab=stars',
      label: 'Yulduzli balans',
      icon: Star,
      isMatch: () => location.pathname === '/wallet' && location.search === '?tab=stars',
    },
    { to: '/landing', label: 'Landing sahifa', icon: Image },
    { to: '/notifications', label: 'Yangiliklar', icon: Newspaper },
    { to: '/promo-banners', label: 'Reklama va aksiyalar', icon: Megaphone },
    {
      to: '/reports',
      label: 'Shikoyatlar va moderatsiya',
      icon: Flag,
      badge: reportCount > 0 ? reportCount : null,
      badgeTone: 'danger',
    },
    { to: '/map', label: 'Hududlar va xarita', icon: Home },
    { to: '/professions', label: 'Kasblar katalogi', icon: Tags },
    { to: '/analytics', label: 'Hisobotlar va analitika', icon: BarChart3 },
    {
      to: '/telegram',
      label: 'Telegram bot',
      icon: Send,
      badge: feedbackCount > 0 ? feedbackCount : null,
      badgeTone: 'danger',
    },
    { to: '/settings', label: 'Sozlamalar', icon: Settings },
  ];

  const OPERATOR_NAV_ITEMS = [
    { to: '/call-center', label: 'Call-Center & Dispetcher', icon: Headphones },
    { to: '/map', label: 'Xarita & Hududlar', icon: Map },
    { to: '/', label: 'Statistika', icon: LayoutDashboard, end: true },
  ];

  const navItems = isOperator ? OPERATOR_NAV_ITEMS : ADMIN_NAV_ITEMS;

  function renderSidebarContent(onNavigate) {
    return (
      <div className="flex flex-col h-full bg-gradient-to-b from-[#0B1324] via-[#0F172A] to-[#0B1324] text-slate-200 select-none">
        <div className="px-4 py-4 flex items-center justify-between border-b border-white/10">
          <button
            type="button"
            onClick={() => {
              navigate('/');
              onNavigate?.();
            }}
            className="flex items-center gap-3 bg-transparent border-0 p-0 cursor-pointer text-left"
          >
            <img
              className="w-9 h-9 rounded-xl bg-white object-contain p-0.5 shadow-sm"
              src={`${import.meta.env.BASE_URL}logo.png`}
              alt="Ishchi"
            />
            <div>
              <div className="text-[17px] font-extrabold text-white leading-tight tracking-tight">
                Ishchi
              </div>
              <div className="text-[11px] font-medium text-slate-400">
                {isOperator ? 'Operator Panel' : 'Admin Panel'}
              </div>
            </div>
          </button>
          {onNavigate && (
            <button
              type="button"
              onClick={onNavigate}
              className="p-1.5 rounded-lg bg-white/10 text-slate-300 border-0 cursor-pointer"
              aria-label="Yopish"
            >
              <X size={18} />
            </button>
          )}
        </div>

        <nav className="flex-1 overflow-y-auto nav-scroll px-3 py-3 space-y-0.5">
          {navItems.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              onClick={() => onNavigate?.()}
              className={({ isActive }) => {
                const active = item.isMatch ? item.isMatch() : isActive;
                return [
                  'flex items-center gap-2.5 px-3 py-2.5 rounded-xl text-[13.5px] font-semibold no-underline transition-all duration-150',
                  active
                    ? 'bg-gradient-to-r from-[#2563EB] to-[#1D4ED8] text-white shadow-[0_6px_18px_rgba(37,99,235,0.35)]'
                    : 'text-slate-300 hover:bg-white/10 hover:text-white',
                ].join(' ');
              }}
            >
              <item.icon size={17} strokeWidth={2.05} className="shrink-0 opacity-90" />
              <span className="flex-1 truncate">{item.label}</span>
              {item.badge != null && (
                <span
                  className={
                    item.badgeTone === 'danger'
                      ? 'px-2 py-0.5 rounded-full text-[11px] font-bold bg-[#EF4444] text-white leading-none'
                      : 'px-2 py-0.5 rounded-full text-[11px] font-bold bg-white/15 text-slate-200 leading-none'
                  }
                >
                  {item.badge}
                </span>
              )}
            </NavLink>
          ))}
        </nav>

        <div className="p-3 border-t border-white/10">
          <div className="rounded-xl bg-white/[0.06] border border-white/10 px-3.5 py-2.5 flex items-center gap-2.5">
            <span className="w-2.5 h-2.5 rounded-full bg-emerald-400 shadow-[0_0_8px_#34d399]" />
            <div className="min-w-0">
              <div className="text-[12.5px] font-bold text-white truncate">Ishchi Platformasi</div>
              <div className="text-[11px] text-slate-400">v1.0.0</div>
            </div>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="app-shell">
      <div className="flex flex-1 min-h-0 overflow-hidden">
        <aside className="hidden lg:block w-[228px] xl:w-[254px] shrink-0 h-full">
          {renderSidebarContent()}
        </aside>

        {mobileMenuOpen && (
          <div className="fixed inset-0 z-50 flex lg:hidden">
            <div className="fixed inset-0 bg-black/50" onClick={() => setMobileMenuOpen(false)} />
            <div className="relative w-[min(272px,84vw)] h-full z-10 shadow-2xl">
              {renderSidebarContent(() => setMobileMenuOpen(false))}
            </div>
          </div>
        )}

        <div className="flex-1 flex flex-col min-w-0 h-full overflow-hidden">
          <header className="h-[62px] shrink-0 bg-surface border-b border-line px-3 sm:px-5 lg:px-6 flex items-center justify-between gap-2 sm:gap-3 z-20">
            <div className="flex items-center gap-2 sm:gap-3 flex-1 min-w-0">
              <button
                type="button"
                onClick={() => setMobileMenuOpen(true)}
                className="lg:hidden p-2 rounded-xl border border-line bg-surface text-text cursor-pointer shrink-0"
                aria-label="Menyu"
              >
                <Menu size={19} />
              </button>

              {!isOperator && (
                <div className="relative flex-1 max-w-[490px] min-w-0">
                  <div className="flex items-center gap-2 bg-bg border border-line rounded-xl px-2.5 sm:px-3 py-1.5 sm:py-2 focus-within:border-primary focus-within:ring-2 focus-within:ring-primary/15 transition-all">
                    <Search size={16} className="text-text-secondary shrink-0" />
                    <input
                      ref={searchRef}
                      type="text"
                      value={query}
                      onFocus={() => setSearchOpen(true)}
                      onChange={(e) => {
                        setQuery(e.target.value);
                        setSearchOpen(true);
                      }}
                      placeholder="Foydalanuvchi, buyurtma, telefon raqam bo'yicha qidirish..."
                      className="flex-1 min-w-0 bg-transparent border-0 outline-none text-[13px] sm:text-[13.5px] text-text placeholder:text-text-secondary"
                    />
                    {query ? (
                      <button
                        type="button"
                        onClick={() => {
                          setQuery('');
                          setSearchResults({ users: [], jobs: [] });
                        }}
                        className="p-0.5 bg-transparent border-0 text-text-secondary cursor-pointer shrink-0"
                      >
                        <X size={14} />
                      </button>
                    ) : (
                      <span className="hidden md:inline-flex items-center gap-1 text-[11px] font-semibold text-text-secondary shrink-0">
                        <kbd className="px-1.5 py-0.5 rounded bg-surface border border-line text-[10.5px]">Ctrl</kbd>
                        <kbd className="px-1.5 py-0.5 rounded bg-surface border border-line text-[10.5px]">K</kbd>
                      </span>
                    )}
                  </div>

                  {searchOpen && query.trim().length >= 2 && (
                    <div className="absolute left-0 top-[calc(100%+6px)] w-[min(490px,calc(100vw-24px))] bg-surface border border-line rounded-2xl shadow-xl p-2 z-50 max-h-[380px] overflow-y-auto">
                      {searching && (
                        <div className="px-3 py-4 text-center text-[13px] text-text-secondary">Qidirilmoqda...</div>
                      )}
                      {!searching && searchResults.users.length === 0 && searchResults.jobs.length === 0 && (
                        <div className="px-3 py-4 text-center text-[13px] text-text-secondary">
                          Mos natija topilmadi
                        </div>
                      )}
                      {!searching && searchResults.users.length > 0 && (
                        <div className="mb-1">
                          <div className="px-2.5 py-1 text-[11px] font-bold uppercase tracking-wider text-text-secondary">
                            Foydalanuvchilar
                          </div>
                          {searchResults.users.map((u) => (
                            <button
                              key={`u-${u.id}`}
                              type="button"
                              onClick={() => {
                                setSearchOpen(false);
                                navigate('/users', { state: { search: u.phone } });
                              }}
                              className="w-full text-left px-3 py-2 rounded-xl bg-transparent border-0 hover:bg-bg cursor-pointer flex items-center justify-between gap-2"
                            >
                              <div className="min-w-0">
                                <div className="text-[13.5px] font-semibold text-text truncate">
                                  {u.fullName || u.phone}
                                </div>
                                <div className="text-[12px] text-text-secondary truncate">
                                  {u.phone} {u.regionName ? `· ${u.regionName}` : ''}
                                </div>
                              </div>
                              <span className="badge badge-neutral shrink-0">
                                {u.role === 'WORKER' ? 'Usta' : u.role === 'EMPLOYER' ? 'Buyurtmachi' : u.role}
                              </span>
                            </button>
                          ))}
                        </div>
                      )}
                      {!searching && searchResults.jobs.length > 0 && (
                        <div>
                          <div className="px-2.5 py-1 text-[11px] font-bold uppercase tracking-wider text-text-secondary">
                            Buyurtmalar
                          </div>
                          {searchResults.jobs.map((j) => (
                            <button
                              key={`j-${j.id}`}
                              type="button"
                              onClick={() => {
                                setSearchOpen(false);
                                navigate('/jobs', { state: { search: j.title } });
                              }}
                              className="w-full text-left px-3 py-2 rounded-xl bg-transparent border-0 hover:bg-bg cursor-pointer flex items-center justify-between gap-2"
                            >
                              <div className="min-w-0">
                                <div className="text-[13.5px] font-semibold text-text truncate">
                                  #{j.id} · {j.title}
                                </div>
                                <div className="text-[12px] text-text-secondary truncate">
                                  {j.regionName} · {Number(j.payment || 0).toLocaleString('uz-UZ')} so&apos;m
                                </div>
                              </div>
                              <span className="badge badge-success shrink-0">{j.status}</span>
                            </button>
                          ))}
                        </div>
                      )}
                    </div>
                  )}
                </div>
              )}
            </div>

            <div className="flex items-center gap-2 shrink-0 relative">
              {!isOperator && (
                <div className="relative">
                  <button
                    type="button"
                    onClick={() => {
                      setAlertsOpen((v) => !v);
                      setProfileMenuOpen(false);
                    }}
                    className="relative w-9 h-9 rounded-xl border border-line bg-surface text-text-secondary hover:text-text flex items-center justify-center cursor-pointer"
                    title="Bildirishnoma va vazifalar"
                  >
                    <Bell size={18} />
                    {totalAlertCount > 0 && (
                      <span className="absolute top-1.5 right-1.5 w-2 h-2 rounded-full bg-[#EF4444] ring-2 ring-surface" />
                    )}
                  </button>

                  {alertsOpen && (
                    <div className="absolute right-0 top-[calc(100%+8px)] w-[min(310px,calc(100vw-24px))] bg-surface border border-line rounded-2xl shadow-xl p-3 z-50">
                      <div className="flex items-center justify-between mb-2">
                        <strong className="text-[13.5px] text-text">Kutilayotgan vazifalar</strong>
                        <span className="badge badge-danger">{totalAlertCount} ta</span>
                      </div>
                      <div className="space-y-1.5 text-[13px]">
                        <button
                          type="button"
                          onClick={() => {
                            setAlertsOpen(false);
                            navigate('/emergency?tab=KYC_PENDING');
                          }}
                          className="w-full text-left px-3 py-2 rounded-xl bg-bg hover:bg-primary/10 border-0 cursor-pointer flex items-center justify-between text-text"
                        >
                          <span>Usta tasdiqlash (KYC)</span>
                          <strong>{kycPending}</strong>
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setAlertsOpen(false);
                            navigate('/emergency?tab=PENDING');
                          }}
                          className="w-full text-left px-3 py-2 rounded-xl bg-bg hover:bg-primary/10 border-0 cursor-pointer flex items-center justify-between text-text"
                        >
                          <span>24/7 shartnoma arizalari</span>
                          <strong>{liveCounts?.pendingContracts || 0}</strong>
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setAlertsOpen(false);
                            navigate('/call-center');
                          }}
                          className="w-full text-left px-3 py-2 rounded-xl bg-bg hover:bg-primary/10 border-0 cursor-pointer flex items-center justify-between text-text"
                        >
                          <span>Call-Center arizalari</span>
                          <strong>{ticketCount}</strong>
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setAlertsOpen(false);
                            navigate('/reports');
                          }}
                          className="w-full text-left px-3 py-2 rounded-xl bg-bg hover:bg-primary/10 border-0 cursor-pointer flex items-center justify-between text-text"
                        >
                          <span>Ochiq shikoyatlar</span>
                          <strong>{liveCounts?.openReports || 0}</strong>
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setAlertsOpen(false);
                            navigate('/telegram');
                          }}
                          className="w-full text-left px-3 py-2 rounded-xl bg-bg hover:bg-primary/10 border-0 cursor-pointer flex items-center justify-between text-text"
                        >
                          <span>Telegram fikr-mulohazalar</span>
                          <strong>{liveCounts?.pendingFeedback || 0}</strong>
                        </button>
                      </div>
                    </div>
                  )}
                </div>
              )}

              {!isOperator && (
                <button
                  type="button"
                  onClick={() => navigate('/settings')}
                  className="hidden sm:flex w-9 h-9 rounded-xl border border-line bg-surface text-text-secondary hover:text-text items-center justify-center cursor-pointer"
                  title="Sozlamalar va yordam"
                >
                  <HelpCircle size={18} />
                </button>
              )}

              <ThemeToggle />

              <div className="relative">
                <button
                  type="button"
                  onClick={() => {
                    setProfileMenuOpen((v) => !v);
                    setAlertsOpen(false);
                  }}
                  className="flex items-center gap-2 pl-1 pr-1.5 py-1 rounded-xl border-0 bg-transparent hover:bg-bg cursor-pointer"
                >
                  <div className="w-8 h-8 rounded-full bg-gradient-to-br from-[#6366F1] to-[#2563EB] text-white font-extrabold text-[13px] flex items-center justify-center shrink-0">
                    {isOperator ? 'O' : 'A'}
                  </div>
                  <div className="hidden sm:block text-left leading-tight">
                    <div className="text-[13px] font-bold text-text">
                      {isOperator ? 'Operator' : 'Admin'}
                    </div>
                    <div className="text-[11px] text-text-secondary">
                      {isOperator ? 'Dispetcher' : 'Superadmin'}
                    </div>
                  </div>
                  <ChevronDown size={14} className="text-text-secondary hidden sm:block" />
                </button>

                {profileMenuOpen && (
                  <div className="absolute right-0 top-[calc(100%+8px)] w-[210px] bg-surface border border-line rounded-2xl shadow-xl p-1.5 z-50">
                    {!isOperator && (
                      <>
                        <button
                          type="button"
                          onClick={() => {
                            setProfileMenuOpen(false);
                            navigate('/analytics');
                          }}
                          className="w-full text-left px-3 py-2 rounded-xl bg-transparent hover:bg-bg border-0 text-[13px] font-semibold text-text flex items-center gap-2 cursor-pointer"
                        >
                          <BarChart3 size={15} /> Hisobotlar va analitika
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setProfileMenuOpen(false);
                            navigate('/settings');
                          }}
                          className="w-full text-left px-3 py-2 rounded-xl bg-transparent hover:bg-bg border-0 text-[13px] font-semibold text-text flex items-center gap-2 cursor-pointer"
                        >
                          <Settings size={15} /> Sozlamalar
                        </button>
                        <div className="my-1 border-t border-line" />
                      </>
                    )}
                    <button
                      type="button"
                      onClick={() => {
                        setProfileMenuOpen(false);
                        logout();
                      }}
                      className="w-full text-left px-3 py-2 rounded-xl bg-transparent hover:bg-danger/10 border-0 text-[13px] font-semibold text-danger flex items-center gap-2 cursor-pointer"
                    >
                      <LogOut size={15} /> Tizimdan chiqish
                    </button>
                  </div>
                )}
              </div>
            </div>
          </header>

          <main
            className="content"
            onClick={() => {
              if (searchOpen) setSearchOpen(false);
              if (alertsOpen) setAlertsOpen(false);
              if (profileMenuOpen) setProfileMenuOpen(false);
            }}
          >
            <Outlet />
          </main>
        </div>
      </div>

      <nav className="bottom-nav">
        {navItems.slice(0, 4).map((item) => (
          <NavLink
            key={item.to}
            to={item.to}
            end={item.end}
            className={({ isActive }) => 'nav-link' + (isActive ? ' active' : '')}
          >
            <item.icon size={18} strokeWidth={2.1} />
            <span className="truncate max-w-full">{item.label.split(' ')[0]}</span>
          </NavLink>
        ))}
        <button
          type="button"
          onClick={() => setMobileMenuOpen(true)}
          className="nav-link bg-transparent border-0 cursor-pointer"
        >
          <Menu size={18} strokeWidth={2.1} />
          <span>Menyu</span>
        </button>
      </nav>
    </div>
  );
}
