import { useCallback, useEffect, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { ShieldCheck, Star, Wallet } from 'lucide-react';
import { api, ApiError } from '../api/client.js';
import { useAppSettings } from '../settings/AppSettingsContext.jsx';
import { KpiCard, PageHeader, PillTabs } from '../components/AdminUI.jsx';

const TX_TYPE_LABELS = {
  TOPUP: "To'ldirish",
  WITHDRAWAL: 'Yechish',
  ADMIN_CREDIT: 'Admin qo\'shdi',
  ADMIN_DEBIT: 'Admin ayirdi',
  BONUS: 'Bonus',
  PREMIUM_PAYMENT: "Premium to'lov",
  JOB_POSTING_FEE: 'Buyurtma joylashtirish',
  JOB_VIEW_FEE: 'Buyurtma ochish',
};

const STAR_TX_TYPE_LABELS = {
  REGISTRATION_BONUS: "Ro'yxatdan o'tish bonusi",
  VERIFICATION_BONUS: 'Identifikatsiya bonusi',
  CHAT_BONUS: 'Chat bonusi',
  ACTIVITY_BONUS: 'Kunlik faollik bonusi',
  STAR_PURCHASE: 'Yulduzcha xaridi',
  JOB_POSTING_FEE: 'Buyurtma joylashtirish',
  JOB_VIEW_FEE: 'Buyurtma ochish',
  ADMIN_CREDIT: "Admin qo'shdi",
  ADMIN_DEBIT: 'Admin ayirdi',
};

export default function WalletPage() {
  const location = useLocation();
  const navigate = useNavigate();
  const { settings } = useAppSettings();
  const isStarsTab = new URLSearchParams(location.search).get('tab') === 'stars';
  const [stats, setStats] = useState(null);

  useEffect(() => {
    api.get('/api/admin/stats', { days: 30 }).then(setStats).catch(() => {});
  }, []);

  return (
    <div className="space-y-4">
      <PageHeader
        title={isStarsTab ? 'Yulduzli balans va bonuslar' : 'Moliya va balanslar'}
        subtitle="Pullik tizimni yoqish/yashirish, yulduzcha bonuslari va foydalanuvchi tranzaksiyalar tarixi"
      />

      <PillTabs
        value={isStarsTab ? 'stars' : 'money'}
        onChange={(tab) => navigate(tab === 'stars' ? '/wallet?tab=stars' : '/wallet')}
        tabs={[
          { value: 'money', label: 'Pul balansi va hamyon' },
          { value: 'stars', label: 'Yulduzli balans (★) va bonuslar' },
        ]}
      />

      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
        <KpiCard
          icon={Wallet}
          tone="emerald"
          label="Umumiy hamyon balansi"
          value={stats ? `${Number(stats.walletTotalBalance || 0).toLocaleString('uz-UZ')} so'm` : '—'}
        />
        <KpiCard
          icon={Star}
          tone="amber"
          label="Jami yulduzchalar"
          value={stats ? `${Number(stats.totalStarsBalance || 0).toLocaleString('uz-UZ')} ★` : '—'}
        />
        <KpiCard
          icon={ShieldCheck}
          tone="blue"
          label="Pullik rejim holati"
          value={settings?.walletEnabled ? 'Hamyon + pullik' : settings?.starsEnabled ? 'Yulduzcha faol' : 'Bepul rejim'}
        />
      </div>

      <WalletFeatureToggle />
      {isStarsTab ? (
        <>
          <StarBonusesSettingsCard />
          <StarTransactionsLedgerCard />
        </>
      ) : (
        <>
          <PaidServicesSettingsCard />
          <TransactionsLedgerCard />
        </>
      )}
    </div>
  );
}

function LedgerCard({ title, description, endpoint, typeLabels, formatAmount, formatBalance }) {
  const [type, setType] = useState('');
  const [searchInput, setSearchInput] = useState('');
  const [search, setSearch] = useState('');
  const [page, setPage] = useState(0);
  const [data, setData] = useState(null);
  const [error, setError] = useState(null);

  useEffect(() => {
    const t = setTimeout(() => { setSearch(searchInput.trim()); setPage(0); }, 350);
    return () => clearTimeout(t);
  }, [searchInput]);

  const load = useCallback(() => {
    setError(null);
    api.get(endpoint, { type: type || undefined, search: search || undefined, page, size: 20, sort: 'createdAt,desc' })
      .then(setData)
      .catch((e) => setError(e instanceof ApiError ? e.message : "Yuklab bo'lmadi"));
  }, [endpoint, type, search, page]);

  useEffect(() => { load(); }, [load]);

  return (
    <div className="card mt-6">
      <h3 className="mt-0 mx-0 mb-1">{title}</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">{description}</p>

      <div className="toolbar">
        <input
          type="text"
          className="input w-full sm:w-auto sm:min-w-[200px]"
          placeholder="Ism yoki telefon bo'yicha qidirish..."
          value={searchInput}
          onChange={(e) => setSearchInput(e.target.value)}
        />
        <select className="select" value={type} onChange={(e) => { setType(e.target.value); setPage(0); }}>
          <option value="">Barcha turlar</option>
          {Object.entries(typeLabels).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
        </select>
        {data && <span className="text-[12.5px] text-text-secondary ml-auto self-center">{data.totalElements.toLocaleString('uz-UZ')} ta yozuv</span>}
      </div>

      {error && <div className="error-text">{error}</div>}

      <div className="table-wrap cards">
        <table>
          <thead>
            <tr>
              <th>Sana</th>
              <th>Foydalanuvchi</th>
              <th>Turi</th>
              <th>Miqdor</th>
              <th>Balans</th>
              <th>Izoh</th>
            </tr>
          </thead>
          <tbody>
            {data?.content.map((tx) => (
              <tr key={tx.id}>
                <td data-label="Sana">{new Date(tx.createdAt).toLocaleString('uz-UZ')}</td>
                <td data-label="Foydalanuvchi">
                  <div>{tx.userFullName || '—'}</div>
                  <div className="text-text-secondary text-[12px]">{tx.userPhone}</div>
                </td>
                <td data-label="Turi">{typeLabels[tx.type] || tx.type}</td>
                <td data-label="Miqdor" className={tx.amount < 0 ? 'text-danger font-semibold tabular-nums' : 'text-success font-semibold tabular-nums'}>
                  {formatAmount(tx.amount)}
                </td>
                <td data-label="Balans" className="tabular-nums">{formatBalance(tx.balanceAfter)}</td>
                <td data-label="Izoh" className="whitespace-normal">{tx.note || '—'}</td>
              </tr>
            ))}
          </tbody>
        </table>
        {data && data.content.length === 0 && <div className="empty-state">Tranzaksiyalar topilmadi</div>}
      </div>

      {data && data.totalPages > 1 && (
        <div className="pagination">
          <button type="button" className="btn btn-outline" disabled={page === 0} onClick={() => setPage((p) => p - 1)}>Oldingi</button>
          <span className="self-center text-[13px]">{page + 1} / {data.totalPages}</span>
          <button type="button" className="btn btn-outline" disabled={data.last} onClick={() => setPage((p) => p + 1)}>Keyingi</button>
        </div>
      )}
    </div>
  );
}

function TransactionsLedgerCard() {
  return (
    <LedgerCard
      title="Pul tranzaksiyalari tarixi"
      description="Barcha foydalanuvchilarning hamyon harakatlari — to'ldirish, yechish, admin tuzatishlari va pullik xizmatlar uchun yechimlar."
      endpoint="/api/admin/wallets/transactions"
      typeLabels={TX_TYPE_LABELS}
      formatAmount={(v) => `${v > 0 ? '+' : ''}${Number(v).toLocaleString('uz-UZ')} so'm`}
      formatBalance={(v) => `${Number(v).toLocaleString('uz-UZ')} so'm`}
    />
  );
}

function StarTransactionsLedgerCard() {
  return (
    <LedgerCard
      title="Yulduzcha (★) tranzaksiyalari tarixi"
      description="Ro'yxatdan o'tish, identifikatsiya, chat/kunlik faollik bonuslari, xaridlar va yulduzcha bilan to'lovlar."
      endpoint="/api/admin/wallets/star-transactions"
      typeLabels={STAR_TX_TYPE_LABELS}
      formatAmount={(v) => `${v > 0 ? '+' : ''}${Number(v).toLocaleString('uz-UZ')} ★`}
      formatBalance={(v) => `${Number(v).toLocaleString('uz-UZ')} ★`}
    />
  );
}

function StarBonusesSettingsCard() {
  const { settings, refresh, starsEnabled } = useAppSettings();
  const [regBonus, setRegBonus] = useState('10');
  const [verifBonus, setVerifBonus] = useState('25');
  const [chatBonus, setChatBonus] = useState('1');
  const [chatCap, setChatCap] = useState('10');
  const [dailyBonus, setDailyBonus] = useState('2');
  const [starPriceUzs, setStarPriceUzs] = useState('100');
  const [allowStarPayment, setAllowStarPayment] = useState(true);
  const [initialized, setInitialized] = useState(false);
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (settings && !initialized) {
      setRegBonus(String(settings.registrationBonusStars ?? 10));
      setVerifBonus(String(settings.verificationBonusStars ?? 25));
      setChatBonus(String(settings.chatBonusStars ?? 1));
      setChatCap(String(settings.dailyChatBonusCap ?? 10));
      setDailyBonus(String(settings.dailyActivityBonusStars ?? 2));
      setStarPriceUzs(String(settings.starPriceUzs ?? 100));
      setAllowStarPayment(settings.allowStarPayment ?? true);
      setInitialized(true);
    }
  }, [settings, initialized]);

  async function save(e) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    setSuccess(null);
    try {
      await api.patch('/api/admin/settings', {
        registrationBonusStars: Math.max(0, Number(regBonus) || 0),
        verificationBonusStars: Math.max(0, Number(verifBonus) || 0),
        chatBonusStars: Math.max(0, Number(chatBonus) || 0),
        dailyChatBonusCap: Math.max(0, Number(chatCap) || 0),
        dailyActivityBonusStars: Math.max(0, Number(dailyBonus) || 0),
        starPriceUzs: Math.max(1, Number(starPriceUzs) || 100),
        allowStarPayment,
      });
      await refresh();
      setSuccess('Yulduzcha bonuslari va kursi saqlandi');
    } catch (err) {
      setError(err instanceof ApiError ? err.message : "Saqlab bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="card mt-6">
      <h3 className="mt-0 mx-0 mb-1">Yulduzcha bonuslari va kursi</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">
        Foydalanuvchilarga beriladigan avtomatik ★ bonuslar va 1 ta yulduzcha narxi.
        {!starsEnabled && (
          <>
            {' '}
            <strong className="text-danger">
              Diqqat: "Yulduzchalar tizimi" hozir o'chirilgan — bonuslar yozilishi uchun yuqoridan yoqing.
            </strong>
          </>
        )}
      </p>
      {!settings && <p className="text-[13px] text-text-secondary">Yuklanmoqda...</p>}
      {settings && (
        <form onSubmit={save}>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3.5">
            <div className="field">
              <label>Ro'yxatdan o'tish bonusi (★)</label>
              <input type="number" min="0" value={regBonus} onChange={(e) => setRegBonus(e.target.value)} disabled={busy} />
            </div>
            <div className="field">
              <label>Identifikatsiya (KYC) bonusi (★)</label>
              <input type="number" min="0" value={verifBonus} onChange={(e) => setVerifBonus(e.target.value)} disabled={busy} />
            </div>
            <div className="field">
              <label>Kunlik faollik bonusi (★)</label>
              <input type="number" min="0" value={dailyBonus} onChange={(e) => setDailyBonus(e.target.value)} disabled={busy} />
            </div>
            <div className="field">
              <label>Har bir chat xabari bonusi (★)</label>
              <input type="number" min="0" value={chatBonus} onChange={(e) => setChatBonus(e.target.value)} disabled={busy} />
            </div>
            <div className="field">
              <label>Kunlik chat bonusi limiti (★)</label>
              <input type="number" min="0" value={chatCap} onChange={(e) => setChatCap(e.target.value)} disabled={busy} />
            </div>
            <div className="field">
              <label>1 ta yulduzcha kursi (so'm)</label>
              <input type="number" min="1" value={starPriceUzs} onChange={(e) => setStarPriceUzs(e.target.value)} disabled={busy} />
            </div>
          </div>
          <div className="field field-checkbox mt-2">
            <input type="checkbox" id="stars-tab-allow-pay" checked={allowStarPayment} onChange={(e) => setAllowStarPayment(e.target.checked)} disabled={busy} />
            <label htmlFor="stars-tab-allow-pay" className="m-0">Yulduzcha (★) bilan xizmatlar uchun to'lashga ruxsat berish</label>
          </div>
          {error && <div className="error-text">{error}</div>}
          {success && <div className="text-success text-[13px] mb-3.5">{success}</div>}
          <button type="submit" className="btn btn-primary" disabled={busy}>
            {busy ? 'Saqlanmoqda...' : 'Saqlash'}
          </button>
        </form>
      )}
    </div>
  );
}

function WalletFeatureToggle() {
  const { settings, refresh } = useAppSettings();
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [busy, setBusy] = useState(false);

  async function patchSettings(patch, msg) {
    if (!settings) return;
    setBusy(true);
    setError(null);
    setSuccess(null);
    try {
      await api.patch('/api/admin/settings', patch);
      await refresh();
      if (msg) setSuccess(msg);
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Amalni bajarib bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  const anyPaidVisible = Boolean(settings?.walletEnabled || settings?.starsEnabled);

  return (
    <div className="card mt-6">
      <h3 className="mt-0 mx-0 mb-1">Pullik tizim va yulduzchalarni boshqarish</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">
        Bu yerdagi sozlama darhol mobil ilovaga ta'sir qiladi — yangi versiya chiqarish shart emas.
      </p>
      {error && <div className="error-text">{error}</div>}
      {success && <div className="text-success text-[13px] mb-3.5">{success}</div>}
      {!settings && !error && <p className="text-[13px] text-text-secondary">Yuklanmoqda...</p>}
      {settings && (
        <div className="flex flex-col gap-3.5">
          <label className={`flex items-center gap-3 ${busy ? 'cursor-default' : 'cursor-pointer'}`}>
            <input
              type="checkbox"
              checked={settings.walletEnabled}
              disabled={busy}
              onChange={() => patchSettings({ walletEnabled: !settings.walletEnabled })}
              className="w-[18px] h-[18px]"
            />
            <span>
              <strong>Pullik tizim (Hamyon va pul balansi)</strong>
              <br />
              <span className="text-[12.5px] text-text-secondary">
                {settings.walletEnabled
                  ? "Faol — ilovada Pul balansi, To'lovlar bo'limi va pullik xizmatlar ko'rinadi"
                  : "Yashirilgan — foydalanuvchilarda pul hamyoni ko'rinmaydi"}
              </span>
            </span>
          </label>

          <label className={`flex items-center gap-3 ${busy ? 'cursor-default' : 'cursor-pointer'}`}>
            <input
              type="checkbox"
              checked={Boolean(settings.starsEnabled)}
              disabled={busy}
              onChange={() => patchSettings({ starsEnabled: !settings.starsEnabled })}
              className="w-[18px] h-[18px]"
            />
            <span>
              <strong>Yulduzchalar tizimi (★ balans va bonuslar)</strong>
              <br />
              <span className="text-[12.5px] text-text-secondary">
                {settings.starsEnabled
                  ? "Faol — Bosh sahifa va Profilda yulduzcha balansi ko'rinadi"
                  : "Yashirilgan — yulduzcha kartalari ilovada ko'rinmaydi"}
              </span>
            </span>
          </label>

          <div className="pt-2 flex flex-wrap gap-2.5">
            {anyPaidVisible ? (
              <button
                type="button"
                className="btn btn-outline"
                disabled={busy}
                onClick={() =>
                  patchSettings(
                    {
                      walletEnabled: false,
                      starsEnabled: false,
                      jobPostingFeeEnabled: false,
                      jobViewFeeEnabled: false,
                    },
                    "Pullik tizim va yulduzchalar to'liq yashirildi (Bepul rejim)"
                  )
                }
              >
                Pullik tizimni to'liq yashirish (Bepul rejim)
              </button>
            ) : (
              <button
                type="button"
                className="btn btn-primary"
                disabled={busy}
                onClick={() =>
                  patchSettings(
                    { walletEnabled: true, starsEnabled: true },
                    'Pullik tizim va yulduzchalar yoqildi'
                  )
                }
              >
                Pullik tizim va yulduzchalarni yoqish
              </button>
            )}
          </div>
        </div>
      )}
    </div>
  );
}

function PaidServicesSettingsCard() {
  const { settings, refresh, walletEnabled, starsEnabled } = useAppSettings();
  const [postingEnabled, setPostingEnabled] = useState(false);
  const [postingFee, setPostingFee] = useState('0');
  const [postingFeeStars, setPostingFeeStars] = useState('20');
  const [viewEnabled, setViewEnabled] = useState(false);
  const [viewFee, setViewFee] = useState('0');
  const [viewFeeStars, setViewFeeStars] = useState('5');
  const [starPriceUzs, setStarPriceUzs] = useState('100');
  const [allowStarPayment, setAllowStarPayment] = useState(true);
  const [initialized, setInitialized] = useState(false);
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (settings && !initialized) {
      setPostingEnabled(settings.jobPostingFeeEnabled ?? false);
      setPostingFee(String(settings.jobPostingFee ?? 0));
      setPostingFeeStars(String(settings.jobPostingFeeStars ?? 20));
      setViewEnabled(settings.jobViewFeeEnabled ?? false);
      setViewFee(String(settings.jobViewFee ?? 0));
      setViewFeeStars(String(settings.jobViewFeeStars ?? 5));
      setStarPriceUzs(String(settings.starPriceUzs ?? 100));
      setAllowStarPayment(settings.allowStarPayment ?? true);
      setInitialized(true);
    }
  }, [settings, initialized]);

  async function save(e) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    setSuccess(null);
    try {
      await api.patch('/api/admin/settings', {
        jobPostingFeeEnabled: postingEnabled,
        jobPostingFee: Number(postingFee) || 0,
        jobPostingFeeStars: Number(postingFeeStars) || 0,
        jobViewFeeEnabled: viewEnabled,
        jobViewFee: Number(viewFee) || 0,
        jobViewFeeStars: Number(viewFeeStars) || 0,
        starPriceUzs: Number(starPriceUzs) || 100,
        allowStarPayment,
      });
      await refresh();
      setSuccess('Saqlandi — mobil ilovada darhol kuchga kiradi');
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Saqlab bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="card mt-6">
      <h3 className="mt-0 mx-0 mb-1">Pullik xizmatlar</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">
        Har bir xizmatning narxi (so'm va yulduzcha) hamda yoqilgan/o'chirilganligi mustaqil sozlanadi.
        {!walletEnabled && !starsEnabled && (
          <>
            {' '}
            <strong className="text-danger">
              Diqqat: "Hamyon" va "Yulduzchalar" hozir o'chirilgan — yuqoridagi bo'limdan kamida bittasini yoqmaguningizcha, pullik xizmatlar ishlamaydi.
            </strong>
          </>
        )}
        {!walletEnabled && starsEnabled && (
          <>
            {' '}
            <span className="text-warning font-semibold">
              Hamyon (so'm) yashirilgan — hozir faqat Yulduzcha (★) orqali to'lov ishlaydi.
            </span>
          </>
        )}
      </p>
      {!settings && <p className="text-[13px] text-text-secondary">Yuklanmoqda...</p>}
      {settings && (
        <form onSubmit={save}>
          <div className="field field-checkbox">
            <input type="checkbox" id="posting-fee-enabled" checked={postingEnabled} onChange={(e) => setPostingEnabled(e.target.checked)} />
            <label htmlFor="posting-fee-enabled" className="m-0">Buyurtma joylashtirish pullik</label>
          </div>
          <div className="field">
            <label>Buyurtma joylashtirish narxi (so'm)</label>
            <input type="number" min="0" value={postingFee} onChange={(e) => setPostingFee(e.target.value)} disabled={!postingEnabled} />
          </div>
          <div className="field">
            <label>Buyurtma joylashtirish narxi (★ yulduzcha)</label>
            <input type="number" min="0" value={postingFeeStars} onChange={(e) => setPostingFeeStars(e.target.value)} disabled={!postingEnabled} />
          </div>
          <div className="field field-checkbox mt-[18px]">
            <input type="checkbox" id="view-fee-enabled" checked={viewEnabled} onChange={(e) => setViewEnabled(e.target.checked)} />
            <label htmlFor="view-fee-enabled" className="m-0">Buyurtmani ochish (kontakt ko'rish) pullik</label>
          </div>
          <div className="field">
            <label>Buyurtmani ochish narxi (so'm)</label>
            <input type="number" min="0" value={viewFee} onChange={(e) => setViewFee(e.target.value)} disabled={!viewEnabled} />
          </div>
          <div className="field">
            <label>Buyurtmani ochish narxi (★ yulduzcha)</label>
            <input type="number" min="0" value={viewFeeStars} onChange={(e) => setViewFeeStars(e.target.value)} disabled={!viewEnabled} />
          </div>
          <div className="field field-checkbox mt-[18px]">
            <input type="checkbox" id="allow-star-payment" checked={allowStarPayment} onChange={(e) => setAllowStarPayment(e.target.checked)} />
            <label htmlFor="allow-star-payment" className="m-0">Yulduzcha (★) bilan to'lashga ruxsat berish</label>
          </div>
          <div className="field">
            <label>1 ta yulduzcha kursi (so'm)</label>
            <input type="number" min="1" value={starPriceUzs} onChange={(e) => setStarPriceUzs(e.target.value)} />
          </div>
          {error && <div className="error-text">{error}</div>}
          {success && <div className="text-success text-[13px] mb-3.5">{success}</div>}
          <button type="submit" className="btn btn-primary" disabled={busy}>
            {busy ? 'Saqlanmoqda...' : 'Saqlash'}
          </button>
        </form>
      )}
    </div>
  );
}
