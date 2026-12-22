import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { api, ApiError } from '../api/client.js';
import { useAppSettings } from '../settings/AppSettingsContext.jsx';
import { useAuth } from '../auth/AuthContext.jsx';
import { useToast } from '../components/Toast.jsx';
import { PageHeader } from '../components/AdminUI.jsx';

export default function SettingsPage() {
  return (
    <div className="space-y-4">
      <PageHeader
        title="Sozlamalar"
        subtitle="Admin va operator akkauntlari xavfsizligi, ilova mavzusi, xarita manbasi va umumiy parametrlar"
      />
      <AdminAccountCard />
      <OperatorAccountsCard />
      <AppThemeSettingsCard />
      <AppInfoSettingsCard />
      <MapSettingsCard />
      <div className="card mt-6 flex flex-wrap items-center justify-between gap-3">
        <div>
          <h3 className="mt-0 mx-0 mb-1">Ommaviy bildirishnomalar</h3>
          <p className="m-0 text-text-secondary text-[13px]">
            Push-bildirishnoma va Telegram ommaviy xabarlari alohida Bildirishnomalar bo'limida boshqariladi.
          </p>
        </div>
        <Link to="/notifications" className="btn btn-outline no-underline shrink-0">
          Bildirishnomalar bo'limiga o'tish →
        </Link>
      </div>
    </div>
  );
}

function OperatorAccountsCard() {
  const toast = useToast();
  const [operators, setOperators] = useState(null);
  const [phone, setPhone] = useState('+998');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);

  const load = () => {
    api.get('/api/admin/operators')
      .then(setOperators)
      .catch((e) => setError(e instanceof ApiError ? e.message : "Operatorlarni yuklab bo'lmadi"));
  };

  useEffect(() => { load(); }, []);

  async function createOperator(e) {
    e.preventDefault();
    setError(null);
    const trimmed = phone.trim();
    if (!/^\+\d{7,15}$/.test(trimmed)) {
      setError("Telefon + va 7–15 ta raqamdan iborat bo'lsin");
      return;
    }
    if (password.length < 8) {
      setError("Parol kamida 8 belgidan iborat bo'lsin");
      return;
    }
    setBusy(true);
    try {
      await api.post('/api/admin/operators', { phone: trimmed, password });
      toast.success('Yangi Call-Center operatori yaratildi');
      setPhone('+998');
      setPassword('');
      load();
    } catch (err) {
      setError(err instanceof ApiError ? err.message : "Operator qo'shib bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  async function toggleActive(op) {
    try {
      await api.patch(`/api/admin/operators/${op.id}/active`, { active: !op.active });
      toast.success(op.active ? 'Operator bloklandi' : 'Operator faollashtirildi');
      load();
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : "Amalni bajarib bo'lmadi");
    }
  }

  async function resetPassword(op) {
    const next = window.prompt(`${op.phone} uchun yangi parol (kamida 8 belgi):`);
    if (!next) return;
    if (next.length < 8) {
      toast.error("Parol kamida 8 belgidan iborat bo'lsin");
      return;
    }
    try {
      await api.patch(`/api/admin/operators/${op.id}/password`, { newPassword: next });
      toast.success("Operator paroli yangilandi");
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : "Parolni yangilab bo'lmadi");
    }
  }

  async function removeOperator(op) {
    if (!window.confirm(`${op.phone} operator akkauntini o'chirasizmi?`)) return;
    try {
      await api.del(`/api/admin/operators/${op.id}`);
      toast.success("Operator o'chirildi");
      load();
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : "O'chirib bo'lmadi");
    }
  }

  return (
    <div className="card mt-6">
      <h3 className="mt-0 mx-0 mb-1">Call-Center operatorlari (OPERATOR)</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">
        1055 Call-Center va xarita bo'limiga kiruvchi dispetcher-operator hisoblarini yaratish va boshqarish.
      </p>

      <form onSubmit={createOperator} className="grid grid-cols-1 sm:grid-cols-3 gap-3 mb-4">
        <input
          type="tel"
          className="input"
          value={phone}
          onChange={(e) => setPhone(e.target.value)}
          placeholder="+998901234567"
          disabled={busy}
        />
        <input
          type="password"
          className="input"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          placeholder="Parol (kamida 8 belgi)"
          autoComplete="new-password"
          disabled={busy}
        />
        <button type="submit" className="btn btn-primary" disabled={busy}>
          {busy ? 'Qo\'shilmoqda...' : '+ Operator qo\'shish'}
        </button>
      </form>

      {error && <div className="error-text">{error}</div>}
      {!operators && !error && <p className="text-[13px] text-text-secondary">Yuklanmoqda...</p>}
      {operators && operators.length === 0 && (
        <div className="text-[13px] text-text-secondary">Hozircha operator hisoblari yo'q.</div>
      )}
      {operators && operators.length > 0 && (
        <div className="table-wrap cards">
          <table>
            <thead>
              <tr>
                <th>ID</th>
                <th>Telefon</th>
                <th>Holat</th>
                <th>Yaratilgan</th>
                <th>Amallar</th>
              </tr>
            </thead>
            <tbody>
              {operators.map((op) => (
                <tr key={op.id}>
                  <td data-label="ID" className="tabular-nums">#{op.id}</td>
                  <td data-label="Telefon" className="font-mono font-semibold">{op.phone}</td>
                  <td data-label="Holat">
                    <span className={`badge ${op.active ? 'badge-success' : 'badge-danger'}`}>
                      {op.active ? 'Faol' : 'Bloklangan'}
                    </span>
                  </td>
                  <td data-label="Yaratilgan">{op.createdAt ? new Date(op.createdAt).toLocaleDateString('uz-UZ') : '—'}</td>
                  <td>
                    <div className="flex flex-wrap gap-1.5">
                      <button type="button" className="btn btn-outline !py-1 !px-2.5 text-[12px]" onClick={() => resetPassword(op)}>
                        Parol
                      </button>
                      <button type="button" className="btn btn-outline !py-1 !px-2.5 text-[12px]" onClick={() => toggleActive(op)}>
                        {op.active ? 'Bloklash' : 'Yoqish'}
                      </button>
                      <button type="button" className="btn btn-danger !py-1 !px-2.5 text-[12px]" onClick={() => removeOperator(op)}>
                        O'chirish
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}

function AdminAccountCard() {
  const { logout } = useAuth();
  const [currentPhone, setCurrentPhone] = useState(null);
  const [phone, setPhone] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [repeat, setRepeat] = useState('');
  const [currentPassword, setCurrentPassword] = useState('');
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    api.get('/api/admin/account').then((a) => {
      setCurrentPhone(a.phone);
      setPhone(a.phone);
    }).catch(() => {});
  }, []);

  async function save(e) {
    e.preventDefault();
    setError(null);
    setSuccess(null);
    const trimmedPhone = phone.trim();
    const phoneChanged = trimmedPhone && trimmedPhone !== currentPhone;
    if (!phoneChanged && !newPassword) {
      setError("Yangi telefon raqam yoki yangi parolni kiriting");
      return;
    }
    if (phoneChanged && !/^\+\d{7,15}$/.test(trimmedPhone)) {
      setError('Telefon + va 7–15 ta raqamdan iborat xalqaro formatda bo\'lishi kerak');
      return;
    }
    if (newPassword && newPassword.length < 8) {
      setError("Yangi parol kamida 8 belgidan iborat bo'lsin");
      return;
    }
    if (newPassword !== repeat) {
      setError('Yangi parol va takrori bir xil emas');
      return;
    }
    if (!currentPassword) {
      setError('Tasdiqlash uchun joriy parolni kiriting');
      return;
    }
    setBusy(true);
    try {
      await api.patch('/api/admin/account', {
        currentPassword,
        phone: phoneChanged ? trimmedPhone : undefined,
        newPassword: newPassword || undefined,
      });
      setSuccess("Saqlandi. Endi yangi ma'lumotlar bilan qayta kirasiz...");
      setTimeout(() => logout(), 2000);
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Saqlab bo'lmadi");
      setBusy(false);
    }
  }

  return (
    <div className="card">
      <h3 className="mt-0 mx-0 mb-1">Kirish ma'lumotlari</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">
        Admin panelga kiriladigan telefon raqam va parol. O'zgartirgandan keyin panel sizni chiqaradi — yangi ma'lumotlar bilan qayta kirasiz.
      </p>
      {currentPhone === null && <p className="text-[13px] text-text-secondary">Yuklanmoqda...</p>}
      {currentPhone !== null && (
        <form onSubmit={save} autoComplete="off">
          <div className="field">
            <label>Login (telefon raqam)</label>
            <input type="tel" value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="+998901234567" disabled={busy} />
          </div>
          <div className="field">
            <label>Yangi parol (o'zgartirmasangiz bo'sh qoldiring)</label>
            <input type="password" value={newPassword} onChange={(e) => setNewPassword(e.target.value)} autoComplete="new-password" disabled={busy} />
          </div>
          <div className="field">
            <label>Yangi parolni takrorlang</label>
            <input type="password" value={repeat} onChange={(e) => setRepeat(e.target.value)} autoComplete="new-password" disabled={busy} />
          </div>
          <div className="field">
            <label>Joriy parol (tasdiqlash uchun)</label>
            <input type="password" value={currentPassword} onChange={(e) => setCurrentPassword(e.target.value)} autoComplete="current-password" disabled={busy} />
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

const THEME_PALETTES = [
  { id: 'sky', color: '#0284C7', label: 'Osmon ko\'k' },
  { id: 'burntOrange', color: '#E8541F', label: 'Qizg\'ish-to\'q sariq' },
  { id: 'blue', color: '#2563EB', label: "Ko'k" },
  { id: 'green', color: '#16A34A', label: 'Yashil' },
  { id: 'violet', color: '#7C3AED', label: 'Binafsha' },
  { id: 'red', color: '#DC2626', label: 'Qizil' },
  { id: 'amber', color: '#D97706', label: 'Amber' },
  { id: 'cyan', color: '#0891B2', label: 'Moviy-yashil' },
  { id: 'brown', color: '#92400E', label: "Jigarrang" },
];

const THEME_MODES = [
  { value: 'LIGHT', label: "Yorug'" },
  { value: 'DARK', label: "Qorong'i" },
  { value: 'SYSTEM', label: "Qurilma bo'yicha (avtomatik)" },
];

function AppThemeSettingsCard() {
  const { settings, refresh } = useAppSettings();
  const [themeMode, setThemeMode] = useState('LIGHT');
  const [seedColor, setSeedColor] = useState('#0284C7');
  const [initialized, setInitialized] = useState(false);
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (settings && !initialized) {
      setThemeMode(settings.defaultThemeMode ?? 'LIGHT');
      setSeedColor(settings.defaultSeedColor ?? '#0284C7');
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
        defaultThemeMode: themeMode,
        defaultSeedColor: seedColor,
      });
      await refresh();
      setSuccess('Saqlandi — yangi o\'rnatilgan ilovalarda darhol qo\'llanadi');
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Saqlab bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="card mt-6">
      <h3 className="mt-0 mx-0 mb-1">Mobil ilovaning standart dizayni</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">
        Foydalanuvchi ilovani birinchi marta ochganda ko'radigan mavzu — o'zi Profil → Mavzu orqali
        keyinchalik o'zgartirmaguncha shu qo'llanadi. Yangi o'rnatilgan ilovalarga tegishli.
      </p>
      {!settings && <p className="text-[13px] text-text-secondary">Yuklanmoqda...</p>}
      {settings && (
        <form onSubmit={save}>
          <div className="field">
            <label>Yorug'lik rejimi</label>
            <select value={themeMode} onChange={(e) => setThemeMode(e.target.value)} disabled={busy}>
              {THEME_MODES.map((m) => (
                <option key={m.value} value={m.value}>{m.label}</option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>Asosiy rang</label>
            <div className="flex gap-2.5 flex-wrap mt-1">
              {THEME_PALETTES.map((p) => (
                <button
                  key={p.id}
                  type="button"
                  title={p.label}
                  onClick={() => setSeedColor(p.color)}
                  disabled={busy}
                  className="w-9 h-9 rounded-full cursor-pointer p-0"
                  style={{
                    background: p.color,
                    border: seedColor.toLowerCase() === p.color.toLowerCase()
                      ? '3px solid var(--text-primary)'
                      : '3px solid transparent',
                    outline: seedColor.toLowerCase() === p.color.toLowerCase()
                      ? '1px solid ' + p.color
                      : 'none',
                  }}
                />
              ))}
            </div>
          </div>
          <div className="field flex items-center gap-3">
            <span className="inline-block w-11 h-11 rounded-xl border border-line" style={{ background: seedColor }} />
            <div className="text-[13px] text-text-secondary">
              Tanlangan rejim: <strong>{THEME_MODES.find((m) => m.value === themeMode)?.label}</strong>
              <br />Rang kodi: <strong>{seedColor}</strong>
            </div>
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

function AppInfoSettingsCard() {
  const { settings, refresh } = useAppSettings();
  const [phone, setPhone] = useState('');
  const [email, setEmail] = useState('');
  const [telegram, setTelegram] = useState('');
  const [aboutText, setAboutText] = useState('');
  const [initialized, setInitialized] = useState(false);
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (settings && !initialized) {
      setPhone(settings.supportPhone ?? '');
      setEmail(settings.supportEmail ?? '');
      setTelegram(settings.supportTelegram ?? '');
      setAboutText(settings.aboutText ?? '');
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
        supportPhone: phone.trim(),
        supportEmail: email.trim(),
        supportTelegram: telegram.trim(),
        aboutText: aboutText.trim(),
      });
      await refresh();
      setSuccess('Saqlandi — mobil ilovada darhol yangilanadi');
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Saqlab bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="card mt-6">
      <h3 className="mt-0 mx-0 mb-1">Ilova haqida ma'lumotlar</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">
        Mobil ilovadagi "Ilova haqida" sahifasida ko'rsatiladi — o'zgartirish darhol kuchga kiradi, yangi versiya kerak emas.
      </p>
      {!settings && <p className="text-[13px] text-text-secondary">Yuklanmoqda...</p>}
      {settings && (
        <form onSubmit={save}>
          <div className="field">
            <label>Aloqa uchun telefon</label>
            <input type="text" value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="+998901234567" disabled={busy} />
          </div>
          <div className="field">
            <label>Elektron pochta</label>
            <input type="text" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="support@example.com" disabled={busy} />
          </div>
          <div className="field">
            <label>Telegram (foydalanuvchi nomi, @ belgisiz)</label>
            <input type="text" value={telegram} onChange={(e) => setTelegram(e.target.value)} placeholder="username" disabled={busy} />
          </div>
          <div className="field">
            <label>Platforma haqida matn</label>
            <textarea
              value={aboutText}
              onChange={(e) => setAboutText(e.target.value)}
              placeholder="Platforma haqida batafsil ma'lumot..."
              rows={8}
            />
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

// Ready-made choices: the built-in OpenStreetMap tiles, or providers that hand out a key for app
// use. {key} is left for the admin to replace with their own.
const MAP_PRESETS = [
  { label: 'OpenStreetMap (standart)', url: '', attribution: '' },
  {
    label: 'MapTiler Streets (kalit kerak)',
    url: 'https://api.maptiler.com/maps/streets-v2/256/{z}/{x}/{y}.png?key={key}',
    attribution: 'MapTiler © OpenStreetMap',
  },
  {
    label: 'Stadia Maps (kalit kerak)',
    url: 'https://tiles.stadiamaps.com/tiles/osm_bright/{z}/{x}/{y}.png?api_key={key}',
    attribution: 'Stadia Maps © OpenStreetMap',
  },
];

function MapSettingsCard() {
  const { settings, refresh } = useAppSettings();
  const [url, setUrl] = useState('');
  const [attribution, setAttribution] = useState('');
  const [initialized, setInitialized] = useState(false);
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (settings && !initialized) {
      setUrl(settings.mapTileUrl ?? '');
      setAttribution(settings.mapAttribution ?? '');
      setInitialized(true);
    }
  }, [settings, initialized]);

  async function save(e) {
    e.preventDefault();
    const trimmed = url.trim();
    if (trimmed.includes('{key}')) {
      setError("Manzildagi {key} o'rniga xizmatdan olingan kalitni qo'ying");
      return;
    }
    setBusy(true);
    setError(null);
    setSuccess(null);
    try {
      await api.patch('/api/admin/settings', { mapTileUrl: trimmed, mapAttribution: attribution.trim() });
      await refresh();
      setSuccess("Saqlandi — ilova xaritalari keyingi ochilishda yangi manzildan yuklanadi");
    } catch (e) {
      setError(e instanceof ApiError ? e.message : "Saqlab bo'lmadi");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="card mt-6">
      <h3 className="mt-0 mx-0 mb-1">Xarita</h3>
      <p className="mt-0 mx-0 mb-4 text-text-secondary text-[13px]">
        Mobil ilovadagi barcha xaritalar shu manzildan chiziladi. Bo'sh qoldirilsa, OpenStreetMap ishlatiladi. Foydalanuvchilar
        ko'payganda kalitli xizmatga (MapTiler, Stadia) o'tish tavsiya etiladi — OpenStreetMap serverlari katta yuklama uchun
        mo'ljallanmagan.
      </p>
      {!settings && <p className="text-[13px] text-text-secondary">Yuklanmoqda...</p>}
      {settings && (
        <form onSubmit={save}>
          <div className="field">
            <label>Tayyor variant</label>
            <select
              value=""
              onChange={(e) => {
                const preset = MAP_PRESETS[Number(e.target.value)];
                if (!preset) return;
                setUrl(preset.url);
                setAttribution(preset.attribution);
              }}
              disabled={busy}
            >
              <option value="">Tanlang...</option>
              {MAP_PRESETS.map((p, i) => (
                <option key={p.label} value={i}>{p.label}</option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>Plitkalar manzili ({'{z}'}, {'{x}'}, {'{y}'} bilan)</label>
            <input
              type="text"
              value={url}
              onChange={(e) => setUrl(e.target.value)}
              placeholder="https://tile.openstreetmap.org/{z}/{x}/{y}.png"
              disabled={busy}
            />
          </div>
          <div className="field">
            <label>Mualliflik yozuvi (xarita burchagida ko'rinadi)</label>
            <input
              type="text"
              value={attribution}
              onChange={(e) => setAttribution(e.target.value)}
              placeholder="OpenStreetMap"
              disabled={busy}
            />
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


