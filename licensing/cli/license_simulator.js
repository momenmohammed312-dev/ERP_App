/**
 * Local License API Simulator & Admin Dashboard Backend (Dev/QA Only)
 *
 * Zero dependencies! Runs with: node tools/license_simulator.js
 * Matches the production Vercel /api/license & /api/issue-offline contract (FEAT-051).
 */

const http = require('http');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const PORT = Number(process.env.PORT) || 8000;
const DB_FILE = path.join(__dirname, 'simulator_db.json');
const FIXTURES_DIR = path.join(__dirname, '..', '..', 'test', 'fixtures', 'license');
const PRIV_KEY_PATH = path.join(FIXTURES_DIR, 'test_private.pem');
const PUB_KEY_PATH = path.join(FIXTURES_DIR, 'test_public.pem');

// 1. Load or Generate RSA Key Pair
let privateKeyPem;
if (fs.existsSync(PRIV_KEY_PATH) && fs.existsSync(PUB_KEY_PATH)) {
  privateKeyPem = fs.readFileSync(PRIV_KEY_PATH, 'utf8');
} else {
  console.log('Generating fresh RSA 2048 keypair...');
  const pair = crypto.generateKeyPairSync('rsa', {
    modulusLength: 2048,
    publicKeyEncoding: { type: 'spki', format: 'pem' },
    privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  });
  privateKeyPem = pair.privateKey;
}

const ALL_MODULES = [
  { id: 'pos', name: 'شاشة الكاشير ونقطة البيع (POS)', core: true },
  { id: 'cash_sales', name: 'المبيعات النقدية', core: true },
  { id: 'credit_sales', name: 'المبيعات الآجلة', core: false },
  { id: 'customers', name: 'إدارة العملاء', core: false },
  { id: 'suppliers', name: 'إدارة الموردين', core: false },
  { id: 'purchases', name: 'المشتريات والتوريد', core: false },
  { id: 'inventory', name: 'المخزون والأصناف', core: true },
  { id: 'reports', name: 'التقارير الأساسية', core: true },
  { id: 'advanced_reports', name: 'التقارير المتقدمة', core: false },
  { id: 'backup', name: 'النسخ الاحتياطي والاستعادة', core: false },
  { id: 'auto_backup', name: 'النسخ الاحتياطي التلقائي', core: false },
  { id: 'staff_management', name: 'إدارة الموظفين', core: false },
  { id: 'attendance', name: 'الحضور والانصراف', core: false },
  { id: 'payroll', name: 'المرتبات والسلفيات', core: false },
  { id: 'custody', name: 'العهد المالية', core: false },
  { id: 'damaged_goods', name: 'الهوالك والتوالف', core: false },
  { id: 'manufacturing', name: 'التصنيع (BOM)', core: false },
  { id: 'admin_dashboard', name: 'لوحة التحكم', core: false },
  { id: 'api_access', name: 'واجهة الربط API', core: false },
];

// 2. Load or Initialize Local Database
let db = {
  licenses: [
    {
      id: '1',
      license_key: 'MO2-TEST-0001',
      customer_name: 'سوبرماركت الأمل (تجريبي)',
      phone: '01000000000',
      plan: 'yearly',
      flavor: 'base',
      license_mode: 'online',
      lease_days: 30,
      max_users: 5,
      price_paid: 4000,
      currency: 'EGP',
      features: ALL_MODULES.map((m) => m.id),
      max_devices: 2,
      expires_at: new Date(Date.now() + 180 * 86400_000).toISOString(),
      status: 'active',
      suspended_reason: null,
      notes: '',
      created_at: new Date().toISOString(),
    },
    {
      id: '2',
      license_key: 'MO2-TEST-BASIC',
      customer_name: 'محل تجريبي (باقة أساسية)',
      phone: '01111111111',
      plan: 'monthly',
      flavor: 'vegetable',
      license_mode: 'online',
      lease_days: 30,
      max_users: 1,
      price_paid: 400,
      currency: 'EGP',
      features: ['pos', 'cash_sales', 'inventory', 'customers', 'suppliers', 'reports'],
      max_devices: 1,
      expires_at: new Date(Date.now() + 15 * 86400_000).toISOString(),
      status: 'active',
      suspended_reason: null,
      notes: '',
      created_at: new Date().toISOString(),
    },
  ],
  devices: [],
  license_events: [],
  trial_installations: [],
};

if (fs.existsSync(DB_FILE)) {
  try {
    const loaded = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
    db = {
      licenses: Array.isArray(loaded.licenses) ? loaded.licenses : db.licenses,
      devices: Array.isArray(loaded.devices) ? loaded.devices : [],
      license_events: Array.isArray(loaded.license_events)
        ? loaded.license_events
        : Array.isArray(loaded.events)
          ? loaded.events
          : [],
      trial_installations: Array.isArray(loaded.trial_installations)
        ? loaded.trial_installations
        : [],
    };
  } catch (e) {
    console.error('Error loading simulator_db.json, using defaults');
  }
}

function saveDb() {
  fs.writeFileSync(DB_FILE, JSON.stringify(db, null, 2), 'utf8');
}

function logEvent(license_id, device_id, event_type, payload = {}) {
  db.license_events.unshift({
    id: 'evt_' + Date.now() + '_' + Math.random().toString(36).slice(2, 6),
    license_id,
    device_id,
    event_type,
    payload,
    created_at: new Date().toISOString(),
  });
  if (db.license_events.length > 500) {
    db.license_events = db.license_events.slice(0, 500);
  }
}

function createSignedLease(payload) {
  const header = { alg: 'RS256', typ: 'JWT' };
  const b64 = (obj) => Buffer.from(JSON.stringify(obj)).toString('base64url');
  const unsignedToken = `${b64(header)}.${b64(payload)}`;
  const signer = crypto.createSign('RSA-SHA256');
  signer.update(unsignedToken);
  const signature = signer.sign(privateKeyPem, 'base64url');
  return `${unsignedToken}.${signature}`;
}

function readJson(req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.on('data', (chunk) => { body += chunk; });
    req.on('end', () => {
      if (!body) return resolve({});
      try { resolve(JSON.parse(body)); } catch (e) { reject(e); }
    });
  });
}

function sendJson(res, data, status = 200) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(data));
}

function enrichLicense(lic) {
  const devs = db.devices.filter((d) => d.license_id === lic.id && d.status === 'active');
  const lastSeen = devs.reduce((latest, d) => {
    if (!d.last_seen) return latest;
    return !latest || new Date(d.last_seen) > new Date(latest) ? d.last_seen : latest;
  }, null);
  return {
    ...lic,
    customer_name: lic.customer_name || lic.client_name || 'عميل',
    phone: lic.phone || lic.client_phone || '',
    flavor: lic.flavor || 'base',
    license_mode: lic.license_mode || 'online',
    lease_days: lic.lease_days === undefined ? 30 : lic.lease_days,
    max_users: lic.max_users || 3,
    price_paid: Number(lic.price_paid || 0),
    currency: lic.currency || 'EGP',
    bound_devices_count: devs.length,
    last_seen: lastSeen,
  };
}

const server = http.createServer(async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PATCH, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, apikey, x-client-info');

  if (req.method === 'OPTIONS') {
    res.writeHead(200);
    return res.end();
  }

  const parsedUrl = new URL(req.url, `http://localhost:${PORT}`);
  const pathname = parsedUrl.pathname;

  try {
    // Health
    if ((pathname === '/health' || pathname === '/api/health') && req.method === 'GET') {
      return sendJson(res, { ok: true, service: 'madar-licensing-simulator', timestamp: new Date().toISOString() });
    }

    // Core License API (/license_api or /api/license)
    if ((pathname === '/license_api' || pathname === '/api/license') && req.method === 'POST') {
      const data = await readJson(req);
      const {
        action = 'checkin',
        license_key,
        hardware_id,
        machine_guid,
        install_uuid,
        device_name,
        platform,
        flavor,
        app_version,
        active_users_count,
        trial_days,
        expires_at: trialExpiresAt,
      } = data;

      const clientIp = req.socket.remoteAddress || '127.0.0.1';
      const now = new Date();

      if (action === 'trial_ping') {
        const hw = String(hardware_id || '').trim();
        if (!hw) return sendJson(res, { error: 'hardware_id is required' }, 400);
        let trial = db.trial_installations.find((t) => t.hardware_id === hw);
        if (!trial) {
          const days = Math.max(1, Number(trial_days) || 7);
          trial = {
            id: 'trl_' + Date.now(),
            hardware_id: hw,
            machine_guid: machine_guid || null,
            install_uuid: install_uuid || null,
            device_name: device_name || 'Trial Device',
            platform: platform || 'windows',
            flavor: flavor || 'base',
            app_version: app_version || '2.3.0',
            trial_days: days,
            first_seen: now.toISOString(),
            last_seen: now.toISOString(),
            expires_at: trialExpiresAt || new Date(now.getTime() + days * 86400_000).toISOString(),
            last_ip: clientIp,
            converted_license_id: null,
          };
          db.trial_installations.unshift(trial);
        } else {
          trial.last_seen = now.toISOString();
          if (device_name) trial.device_name = device_name;
          if (flavor) trial.flavor = flavor;
          if (app_version) trial.app_version = app_version;
          trial.last_ip = clientIp;
        }
        saveDb();
        return sendJson(res, { status: 'recorded', server_time: now.toISOString() });
      }

      const lic = db.licenses.find((l) => l.license_key === String(license_key || '').trim());
      if (!lic) return sendJson(res, { error: 'Invalid license key' }, 404);

      if (lic.status !== 'active') {
        logEvent(lic.id, null, 'reject', { reason: `license_${lic.status}`, action, hardware_id, ip: clientIp });
        saveDb();
        return sendJson(res, {
          error: `License is ${lic.status}`,
          suspended_reason: lic.suspended_reason || null,
        }, 403);
      }

      if (lic.expires_at && new Date(lic.expires_at) < now) {
        logEvent(lic.id, null, 'reject', { reason: 'license_expired', action, hardware_id, ip: clientIp });
        saveDb();
        return sendJson(res, { error: 'License expired', license_expires_at: lic.expires_at }, 403);
      }

      const normHw = hardware_id ? String(hardware_id).trim() || null : null;
      const normMg = machine_guid ? String(machine_guid).trim() || null : null;
      const normIu = install_uuid ? String(install_uuid).trim() || null : null;

      let dev = db.devices.find(
        (d) =>
          d.license_id === lic.id &&
          ((normHw && d.hardware_id === normHw) ||
            (normMg && d.machine_guid === normMg) ||
            (normIu && d.install_uuid === normIu)),
      );

      if (!dev) {
        const activeDevs = db.devices.filter((d) => d.license_id === lic.id && d.status === 'active');
        if (activeDevs.length >= (lic.max_devices || 1)) {
          logEvent(lic.id, null, 'reject', { reason: 'device_limit_reached', hardware_id: normHw, ip: clientIp });
          saveDb();
          return sendJson(res, { error: 'Device limit reached for this license. Contact support to transfer.' }, 403);
        }
        dev = {
          id: 'dev_' + Date.now(),
          license_id: lic.id,
          hardware_id: normHw,
          machine_guid: normMg,
          install_uuid: normIu,
          device_name: device_name || 'Device',
          platform: platform || 'windows',
          flavor: flavor || lic.flavor || 'base',
          app_version: app_version || '2.3.0',
          active_users_count: Math.max(1, Number(active_users_count) || 1),
          last_ip: clientIp,
          status: 'active',
          first_seen: now.toISOString(),
          last_seen: now.toISOString(),
        };
        db.devices.push(dev);
        logEvent(lic.id, dev.id, 'activate', { device_name: dev.device_name, hardware_id: normHw, flavor: dev.flavor, ip: clientIp });
      } else {
        if (dev.status !== 'active') {
          logEvent(lic.id, dev.id, 'reject', { reason: 'device_blocked', hardware_id: normHw, ip: clientIp });
          saveDb();
          return sendJson(res, { error: 'Device blocked' }, 403);
        }
        dev.last_seen = now.toISOString();
        if (normHw) dev.hardware_id = normHw;
        if (normMg) dev.machine_guid = normMg;
        if (normIu) dev.install_uuid = normIu;
        if (device_name) dev.device_name = device_name;
        if (flavor) dev.flavor = flavor;
        if (app_version) dev.app_version = app_version;
        dev.active_users_count = Math.max(1, Number(active_users_count) || dev.active_users_count || 1);
        dev.last_ip = clientIp;
        logEvent(lic.id, dev.id, 'checkin', { device_name: dev.device_name, flavor: dev.flavor, app_version: dev.app_version, ip: clientIp });
      }
      saveDb();

      const leaseDays = lic.license_mode === 'offline_file' ? null : (lic.lease_days ?? 30);
      let leaseExpiry = leaseDays && leaseDays > 0
        ? new Date(now.getTime() + leaseDays * 86400_000)
        : new Date(now.getTime() + 36500 * 86400_000);
      if (lic.expires_at && new Date(lic.expires_at) < leaseExpiry) {
        leaseExpiry = new Date(lic.expires_at);
      }

      const nowSec = Math.floor(now.getTime() / 1000);
      const expSec = Math.floor(leaseExpiry.getTime() / 1000);
      const leaseToken = createSignedLease({
        license_key: lic.license_key,
        hardware_id: normHw || dev.hardware_id || null,
        machine_guid: normMg || dev.machine_guid || null,
        install_uuid: normIu || dev.install_uuid || null,
        plan: lic.plan,
        features: lic.features,
        max_users: lic.max_users || 3,
        flavor: lic.flavor || 'base',
        license_mode: lic.license_mode || 'online',
        customer_name: lic.customer_name || null,
        license_expires_at: lic.expires_at,
        status: 'active',
        iat: nowSec,
        exp: expSec,
      });

      const daysRemaining = lic.expires_at
        ? Math.max(0, Math.ceil((new Date(lic.expires_at).getTime() - now.getTime()) / 86400_000))
        : null;

      return sendJson(res, {
        status: 'success',
        lease_token: leaseToken,
        expires_at: leaseExpiry.toISOString(),
        license_expires_at: lic.expires_at,
        days_remaining: daysRemaining,
        server_time: now.toISOString(),
      });
    }

    // Admin REST APIs
    if (pathname === '/admin/licenses' && req.method === 'GET') {
      return sendJson(res, { licenses: db.licenses.map(enrichLicense), devices: db.devices });
    }

    if (pathname === '/admin/licenses' && req.method === 'POST') {
      const data = await readJson(req);
      const randomKey =
        'POS-' +
        crypto.randomBytes(2).toString('hex').toUpperCase() +
        '-' +
        crypto.randomBytes(2).toString('hex').toUpperCase() +
        '-' +
        crypto.randomBytes(2).toString('hex').toUpperCase();
      const newLic = {
        id: String(Date.now()),
        license_key: data.license_key || randomKey,
        customer_name: data.customer_name || data.client_name || 'عميل جديد',
        phone: data.phone || data.client_phone || '',
        plan: data.plan || 'yearly',
        flavor: data.flavor || 'base',
        license_mode: data.license_mode || 'online',
        lease_days: data.lease_days === undefined ? 30 : data.lease_days,
        max_users: parseInt(data.max_users, 10) || 3,
        price_paid: Number(data.price_paid) || 0,
        currency: data.currency || 'EGP',
        features: Array.isArray(data.features) ? data.features : ['pos', 'cash_sales', 'inventory', 'reports'],
        max_devices: parseInt(data.max_devices, 10) || 1,
        expires_at: data.expires_at || null,
        status: data.status || 'active',
        suspended_reason: data.suspended_reason || null,
        notes: data.notes || '',
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      };
      db.licenses.unshift(newLic);
      saveDb();
      return sendJson(res, enrichLicense(newLic));
    }

    if (pathname.startsWith('/admin/licenses/') && req.method === 'PATCH') {
      const id = pathname.split('/admin/licenses/')[1];
      const updates = await readJson(req);
      const lic = db.licenses.find((l) => l.id === id);
      if (!lic) return sendJson(res, { error: 'License not found' }, 404);
      Object.assign(lic, updates, { updated_at: new Date().toISOString() });
      saveDb();
      return sendJson(res, enrichLicense(lic));
    }

    if (pathname.startsWith('/admin/licenses/') && req.method === 'DELETE') {
      const id = pathname.split('/admin/licenses/')[1];
      db.licenses = db.licenses.filter((l) => l.id !== id);
      db.devices = db.devices.filter((d) => d.license_id !== id);
      saveDb();
      return sendJson(res, { success: true });
    }

    if (pathname === '/admin/devices' && req.method === 'GET') {
      const licId = parsedUrl.searchParams.get('license_id');
      const items = (licId ? db.devices.filter((d) => d.license_id === licId) : db.devices).map((d) => {
        const lic = db.licenses.find((l) => l.id === d.license_id);
        return {
          ...d,
          licenses: lic ? { license_key: lic.license_key, customer_name: lic.customer_name, status: lic.status } : null,
        };
      });
      return sendJson(res, { devices: items });
    }

    if (pathname.startsWith('/admin/devices/') && req.method === 'DELETE') {
      const id = pathname.split('/admin/devices/')[1];
      db.devices = db.devices.filter((d) => d.id !== id);
      saveDb();
      return sendJson(res, { success: true });
    }

    if (pathname === '/admin/events' && req.method === 'GET') {
      const limit = Number(parsedUrl.searchParams.get('limit')) || 100;
      const events = db.license_events.slice(0, limit).map((e) => {
        const lic = db.licenses.find((l) => l.id === e.license_id);
        const dev = db.devices.find((d) => d.id === e.device_id);
        return {
          ...e,
          licenses: lic ? { license_key: lic.license_key, customer_name: lic.customer_name } : null,
          devices: dev ? { device_name: dev.device_name, hardware_id: dev.hardware_id } : null,
        };
      });
      return sendJson(res, { events });
    }

    if (pathname === '/admin/trials' && req.method === 'GET') {
      return sendJson(res, { trials: db.trial_installations });
    }

    if (pathname.startsWith('/admin/trials/') && req.method === 'PATCH') {
      const id = pathname.split('/admin/trials/')[1];
      const updates = await readJson(req);
      const trial = db.trial_installations.find((t) => t.id === id);
      if (!trial) return sendJson(res, { error: 'Trial not found' }, 404);
      Object.assign(trial, updates);
      saveDb();
      return sendJson(res, trial);
    }

    if ((pathname === '/admin/issue_offline' || pathname === '/api/issue-offline') && req.method === 'POST') {
      const { license_id, hardware_id, machine_guid, install_uuid, device_name } = await readJson(req);
      const lic = db.licenses.find((l) => l.id === license_id);
      if (!lic) return sendJson(res, { error: 'License not found' }, 404);
      const normHw = hardware_id ? String(hardware_id).trim() || null : null;
      const normMg = machine_guid ? String(machine_guid).trim() || null : null;
      const normIu = install_uuid ? String(install_uuid).trim() || null : null;
      if (!normHw && !normMg && !normIu) {
        return sendJson(res, { error: 'At least one device identifier is required' }, 400);
      }
      const now = new Date();
      let dev = db.devices.find(
        (d) =>
          d.license_id === lic.id &&
          ((normHw && d.hardware_id === normHw) ||
            (normMg && d.machine_guid === normMg) ||
            (normIu && d.install_uuid === normIu)),
      );
      if (!dev) {
        dev = {
          id: 'dev_' + Date.now(),
          license_id: lic.id,
          hardware_id: normHw,
          machine_guid: normMg,
          install_uuid: normIu,
          device_name: device_name || 'Offline Device',
          platform: 'windows',
          flavor: lic.flavor || 'base',
          status: 'active',
          first_seen: now.toISOString(),
          last_seen: now.toISOString(),
        };
        db.devices.push(dev);
      } else {
        dev.last_seen = now.toISOString();
        dev.status = 'active';
      }
      logEvent(lic.id, dev.id, 'issue_offline_file', { hardware_id: normHw, device_name: dev.device_name });
      saveDb();

      const leaseExpiry = lic.expires_at
        ? new Date(lic.expires_at)
        : new Date(now.getTime() + 36500 * 86400_000);
      const jwt = createSignedLease({
        license_key: lic.license_key,
        hardware_id: normHw || dev.hardware_id || null,
        machine_guid: normMg || dev.machine_guid || null,
        install_uuid: normIu || dev.install_uuid || null,
        plan: lic.plan,
        features: lic.features,
        max_users: lic.max_users || 3,
        flavor: lic.flavor || 'base',
        license_mode: 'offline_file',
        customer_name: lic.customer_name || null,
        license_expires_at: lic.expires_at,
        status: 'active',
        iat: Math.floor(now.getTime() / 1000),
        exp: Math.floor(leaseExpiry.getTime() / 1000),
      });
      const safeName = String(lic.customer_name || lic.license_key)
        .replace(/[^a-zA-Z0-9\u0600-\u06FF_-]+/g, '_')
        .slice(0, 40);
      return sendJson(res, {
        status: 'success',
        filename: `${safeName}_${lic.license_key}.madarlicense`,
        envelope: { madar_license_envelope: 'v1', lease: jwt },
      });
    }

    // Serve built admin dashboard
    const DIST_DIR = path.join(__dirname, '..', 'portal', 'dist');
    const isRoot = pathname === '/' || pathname === '';
    const requestedFile = isRoot
      ? path.join(DIST_DIR, 'index.html')
      : path.join(DIST_DIR, path.normalize(pathname).replace(/^[/\\]+/, ''));

    if (fs.existsSync(requestedFile) && fs.statSync(requestedFile).isFile()) {
      const ext = path.extname(requestedFile).toLowerCase();
      const mimeTypes = {
        '.html': 'text/html; charset=utf-8',
        '.js': 'application/javascript; charset=utf-8',
        '.css': 'text/css; charset=utf-8',
        '.svg': 'image/svg+xml',
        '.png': 'image/png',
        '.jpg': 'image/jpeg',
        '.ico': 'image/x-icon',
        '.json': 'application/json',
        '.woff2': 'font/woff2',
      };
      res.writeHead(200, { 'Content-Type': mimeTypes[ext] || 'application/octet-stream' });
      if (req.method === 'HEAD') return res.end();
      return fs.createReadStream(requestedFile).pipe(res);
    }

    const isApi = pathname.startsWith('/admin/') || pathname.startsWith('/api/') || pathname.startsWith('/license_api');
    if ((req.method === 'GET' || req.method === 'HEAD') && !isApi && fs.existsSync(path.join(DIST_DIR, 'index.html'))) {
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      if (req.method === 'HEAD') return res.end();
      return fs.createReadStream(path.join(DIST_DIR, 'index.html')).pipe(res);
    }

    return sendJson(res, { error: 'Endpoint not found' }, 404);
  } catch (e) {
    return sendJson(res, { error: e.message }, 500);
  }
});

server.listen(PORT, () => {
  console.log(`MADAR License Simulator running at http://localhost:${PORT}`);
});
