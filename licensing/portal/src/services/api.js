import { createClient } from '@supabase/supabase-js';

const CONFIG_KEY = 'pos_admin_mode_v2';

function getEnvSupabaseUrl() {
  return (import.meta.env.VITE_SUPABASE_URL || '').trim();
}

function getEnvSupabaseAnonKey() {
  return (import.meta.env.VITE_SUPABASE_ANON_KEY || '').trim();
}

export class LicenseApiService {
  constructor() {
    this.config = this.loadConfig();
    this.supabase = null;
    this.initSupabase();
  }

  loadConfig() {
    const envUrl = getEnvSupabaseUrl();
    const envKey = getEnvSupabaseAnonKey();
    const hasEnv = Boolean(envUrl && envKey);

    let savedMode = null;
    let savedSimulatorUrl = 'http://localhost:8000';
    if (import.meta.env.DEV) {
      try {
        const raw = localStorage.getItem(CONFIG_KEY);
        if (raw) {
          const parsed = JSON.parse(raw);
          savedMode = parsed.mode || null;
          savedSimulatorUrl = parsed.simulatorUrl || savedSimulatorUrl;
        }
      } catch (_) {}
    }

    return {
      mode: savedMode || (hasEnv ? 'supabase' : 'simulator'),
      supabaseUrl: envUrl,
      supabaseKey: envKey,
      simulatorUrl: savedSimulatorUrl,
      hasEnv,
    };
  }

  saveConfig(newConfig) {
    // Only allow switching to local simulator in development builds; never store secrets in localStorage.
    if (import.meta.env.DEV) {
      const next = {
        mode: newConfig.mode === 'simulator' ? 'simulator' : 'supabase',
        simulatorUrl: newConfig.simulatorUrl || 'http://localhost:8000',
      };
      localStorage.setItem(CONFIG_KEY, JSON.stringify(next));
      this.config = { ...this.config, ...next };
    }
    this.initSupabase();
  }

  initSupabase() {
    if (this.config.mode === 'supabase' && this.config.supabaseUrl && this.config.supabaseKey) {
      this.supabase = createClient(this.config.supabaseUrl, this.config.supabaseKey, {
        auth: {
          persistSession: true,
          autoRefreshToken: true,
          detectSessionInUrl: false,
        },
      });
    } else {
      this.supabase = null;
    }
  }

  get isSupabaseMode() {
    return this.config.mode === 'supabase' && Boolean(this.supabase);
  }

  // --- Auth (Supabase Mode Only) ---
  async getSession() {
    if (!this.supabase) return null;
    const { data, error } = await this.supabase.auth.getSession();
    if (error) throw error;
    return data.session;
  }

  onAuthStateChange(callback) {
    if (!this.supabase) return { data: { subscription: { unsubscribe: () => {} } } };
    return this.supabase.auth.onAuthStateChange(callback);
  }

  async signIn(email, password) {
    if (!this.supabase) {
      throw new Error('إعدادات Supabase غير متوفرة في بيئة التشغيل.');
    }
    const { data, error } = await this.supabase.auth.signInWithPassword({ email, password });
    if (error) throw error;

    // Verify admin membership right away
    const { data: adminRow, error: adminErr } = await this.supabase
      .from('admin_users')
      .select('user_id, email, role')
      .eq('user_id', data.user.id)
      .maybeSingle();

    if (adminErr || !adminRow) {
      await this.supabase.auth.signOut();
      throw new Error('هذا الحساب غير مصرح له بالدخول إلى لوحة إدارة التراخيص.');
    }
    return data;
  }

  async signOut() {
    if (!this.supabase) return;
    await this.supabase.auth.signOut();
  }

  // --- Key Generation ---
  generateRandomKey(prefix = 'POS') {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    const segment = (len = 4) => {
      const buf = new Uint8Array(len);
      crypto.getRandomValues(buf);
      let res = '';
      for (let i = 0; i < len; i++) {
        res += chars[buf[i] % chars.length];
      }
      return res;
    };
    return `${prefix}-${segment(4)}-${segment(4)}-${segment(4)}`;
  }

  // --- Normalization ---
  _normalizeLicense(row) {
    const activeDevices = Array.isArray(row.devices)
      ? row.devices.filter((d) => !d.status || d.status === 'active')
      : [];
    const lastSeen = activeDevices.reduce((latest, d) => {
      if (!d.last_seen) return latest;
      return !latest || new Date(d.last_seen) > new Date(latest) ? d.last_seen : latest;
    }, row.last_seen || null);

    return {
      ...row,
      customer_name: row.customer_name || row.client_name || 'بدون اسم',
      phone: row.phone || row.client_phone || '',
      flavor: row.flavor || 'base',
      license_mode: row.license_mode || 'online',
      lease_days: row.lease_days === undefined ? 30 : row.lease_days,
      max_users: Number(row.max_users) || 3,
      max_devices: Number(row.max_devices) || 1,
      price_paid: Number(row.price_paid) || 0,
      currency: row.currency || 'EGP',
      duration_minutes: row.duration_minutes ? Number(row.duration_minutes) : null,
      activated_at: row.activated_at || null,
      features: Array.isArray(row.features) ? row.features : [],
      bound_devices_count:
        row.bound_devices_count !== undefined
          ? Number(row.bound_devices_count)
          : activeDevices.length,
      last_seen: lastSeen,
    };
  }

  // --- Licenses CRUD ---
  async getLicenses() {
    if (this.supabase) {
      const { data, error } = await this.supabase
        .from('licenses')
        .select('*, devices(id, status, last_seen)')
        .order('created_at', { ascending: false });

      if (error) throw error;
      return (data || []).map((row) => this._normalizeLicense(row));
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/licenses`);
    if (!res.ok) throw new Error('تعذر الاتصال بالمحاكي المحلي');
    const json = await res.json();
    return (json.licenses || []).map((row) => this._normalizeLicense(row));
  }

  async createLicense(licenseData) {
    const payload = {
      license_key: String(licenseData.license_key || '').trim(),
      customer_name: String(licenseData.customer_name || '').trim(),
      phone: String(licenseData.phone || '').trim() || null,
      status: licenseData.status || 'active',
      plan: licenseData.plan || 'yearly',
      flavor: licenseData.flavor || 'base',
      license_mode: licenseData.license_mode || 'online',
      lease_days:
        licenseData.license_mode === 'offline_file'
          ? null
          : licenseData.lease_days === '' || licenseData.lease_days === null || licenseData.lease_days === undefined
            ? 30
            : Number(licenseData.lease_days),
      max_devices: Math.max(1, Number(licenseData.max_devices) || 1),
      max_users: Math.max(1, Number(licenseData.max_users) || 3),
      price_paid: Math.max(0, Number(licenseData.price_paid) || 0),
      currency: licenseData.currency || 'EGP',
      expires_at: licenseData.expires_at || null,
      duration_minutes: licenseData.duration_minutes
        ? Math.max(1, Number(licenseData.duration_minutes))
        : null,
      features: Array.isArray(licenseData.features) ? licenseData.features : [],
      suspended_reason: licenseData.suspended_reason || null,
      notes: licenseData.notes || '',
    };

    if (this.supabase) {
      const { data, error } = await this.supabase
        .from('licenses')
        .insert([payload])
        .select()
        .single();
      if (error) throw error;
      return this._normalizeLicense(data);
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/licenses`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });
    if (!res.ok) throw new Error('فشل إنشاء الترخيص في المحاكي المحلي');
    return this._normalizeLicense(await res.json());
  }

  async updateLicense(id, updates) {
    const allowed = {
      customer_name: updates.customer_name,
      phone: updates.phone,
      license_key: updates.license_key,
      status: updates.status,
      plan: updates.plan,
      flavor: updates.flavor,
      license_mode: updates.license_mode,
      lease_days:
        updates.license_mode === 'offline_file'
          ? null
          : updates.lease_days === ''
            ? null
            : updates.lease_days,
      max_devices: updates.max_devices !== undefined ? Math.max(1, Number(updates.max_devices) || 1) : undefined,
      max_users: updates.max_users !== undefined ? Math.max(1, Number(updates.max_users) || 1) : undefined,
      price_paid: updates.price_paid !== undefined ? Math.max(0, Number(updates.price_paid) || 0) : undefined,
      currency: updates.currency,
      expires_at: updates.expires_at,
      duration_minutes:
        updates.duration_minutes === undefined
          ? undefined
          : updates.duration_minutes === null
            ? null
            : Math.max(1, Number(updates.duration_minutes)),
      features: updates.features,
      suspended_reason: updates.suspended_reason,
      notes: updates.notes,
    };

    Object.keys(allowed).forEach((k) => {
      if (allowed[k] === undefined) delete allowed[k];
    });

    if (this.supabase) {
      const { data, error } = await this.supabase
        .from('licenses')
        .update(allowed)
        .eq('id', id)
        .select()
        .single();
      if (error) throw error;
      return this._normalizeLicense(data);
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/licenses/${id}`, {
      method: 'PATCH',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(allowed),
    });
    if (!res.ok) throw new Error('فشل تحديث الترخيص');
    return this._normalizeLicense(await res.json());
  }

  async extendLicense(license, addDays) {
    if (!license.expires_at && Number(license.duration_minutes) > 0 && !license.activated_at) {
      return this.updateLicense(license.id, {
        duration_minutes: Number(license.duration_minutes) + addDays * 1440,
        status: license.status === 'suspended' ? 'suspended' : 'active',
      });
    }
    const now = Date.now();
    const currentExp = license.expires_at ? new Date(license.expires_at).getTime() : now;
    const baseTime = currentExp > now ? currentExp : now;
    const nextExpiry = new Date(baseTime + addDays * 86400_000).toISOString();
    return this.updateLicense(license.id, {
      expires_at: nextExpiry,
      status: license.status === 'suspended' ? 'suspended' : 'active',
    });
  }

  async deleteLicense(id) {
    if (this.supabase) {
      const { error } = await this.supabase.from('licenses').delete().eq('id', id);
      if (error) throw error;
      return true;
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/licenses/${id}`, {
      method: 'DELETE',
    });
    if (!res.ok) throw new Error('فشل حذف الترخيص');
    return true;
  }

  // --- Devices ---
  async getDevices(licenseId) {
    if (this.supabase) {
      const { data, error } = await this.supabase
        .from('devices')
        .select('*')
        .eq('license_id', licenseId)
        .order('last_seen', { ascending: false });
      if (error) throw error;
      return data || [];
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/devices?license_id=${encodeURIComponent(licenseId)}`);
    if (!res.ok) throw new Error('تعذر جلب الأجهزة');
    const json = await res.json();
    return json.devices || [];
  }

  async getAllDevices() {
    if (this.supabase) {
      const { data, error } = await this.supabase
        .from('devices')
        .select('*, licenses(license_key, customer_name, status)')
        .order('last_seen', { ascending: false });
      if (error) throw error;
      return data || [];
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/devices`);
    if (!res.ok) throw new Error('تعذر جلب الأجهزة');
    const json = await res.json();
    return json.devices || [];
  }

  async unbindDevice(deviceId) {
    if (this.supabase) {
      const { error } = await this.supabase.from('devices').delete().eq('id', deviceId);
      if (error) throw error;
      return true;
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/devices/${deviceId}`, {
      method: 'DELETE',
    });
    if (!res.ok) throw new Error('فشل فك ربط الجهاز');
    return true;
  }

  // --- Audit Events ---
  async getAuditLogs(limit = 100) {
    if (this.supabase) {
      const { data, error } = await this.supabase
        .from('license_events')
        .select('*, licenses(license_key, customer_name), devices(device_name, hardware_id)')
        .order('created_at', { ascending: false })
        .limit(limit);
      if (error) throw error;
      return data || [];
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/events?limit=${limit}`);
    if (!res.ok) throw new Error('تعذر جلب سجل الأحداث');
    const json = await res.json();
    return json.events || [];
  }

  // --- Trial Installations ---
  async getTrialInstallations() {
    if (this.supabase) {
      const { data, error } = await this.supabase
        .from('trial_installations')
        .select('*')
        .order('last_seen', { ascending: false });
      if (error) throw error;
      return data || [];
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/trials`);
    if (!res.ok) throw new Error('تعذر جلب النسخ التجريبية');
    const json = await res.json();
    return json.trials || [];
  }

  async linkConvertedTrial(trialId, licenseId) {
    if (this.supabase) {
      const { error } = await this.supabase
        .from('trial_installations')
        .update({ converted_license_id: licenseId })
        .eq('id', trialId);
      if (error) throw error;
      return true;
    }

    const res = await fetch(`${this.config.simulatorUrl}/admin/trials/${trialId}`, {
      method: 'PATCH',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ converted_license_id: licenseId }),
    });
    if (!res.ok) throw new Error('تعذر تحديث حالة التحويل');
    return true;
  }

  // --- Offline .madarlicense Export ---
  async issueOfflineLicenseFile(licenseId, { hardware_id, machine_guid, install_uuid, device_name }) {
    const endpoint = this.supabase
      ? (import.meta.env.VITE_ISSUE_OFFLINE_URL || `${this.config.supabaseUrl}/functions/v1/issue_offline_license`)
      : `${this.config.simulatorUrl}/admin/issue_offline`;

    const headers = { 'Content-Type': 'application/json' };
    if (this.supabase) {
      const session = await this.getSession();
      if (!session?.access_token) {
        throw new Error('انتهت جلسة الدخول. يرجى تسجيل الدخول مرة أخرى.');
      }
      headers.Authorization = `Bearer ${session.access_token}`;
      headers.apikey = this.config.supabaseKey;
    }

    const res = await fetch(endpoint, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        license_id: licenseId,
        hardware_id: hardware_id || null,
        machine_guid: machine_guid || null,
        install_uuid: install_uuid || null,
        device_name: device_name || null,
      }),
    });

    const data = await res.json();
    if (!res.ok) {
      throw new Error(data?.error || 'تعذر إصدار ملف الترخيص الأوفلاين');
    }

    // Trigger browser download of .madarlicense JSON envelope
    const blob = new Blob([JSON.stringify(data.envelope, null, 2)], {
      type: 'application/json;charset=utf-8',
    });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = data.filename || 'madar.madarlicense';
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);

    return data;
  }
}

export const api = new LicenseApiService();
