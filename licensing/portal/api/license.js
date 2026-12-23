import { createClient } from '@supabase/supabase-js';
import { SignJWT, importPKCS8 } from 'jose';

function setCors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'authorization, x-client-info, apikey, content-type');
}

function getClientIp(req) {
  const fwd = req.headers['x-forwarded-for'];
  if (typeof fwd === 'string' && fwd.length > 0) {
    return fwd.split(',')[0].trim();
  }
  return req.headers['x-real-ip'] || null;
}

function parseBody(req) {
  if (!req.body) return {};
  if (typeof req.body === 'string') {
    try {
      return JSON.parse(req.body);
    } catch {
      return null;
    }
  }
  return req.body;
}

export default async function handler(req, res) {
  setCors(res);

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  try {
    const supabaseUrl = process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL || '';
    const supabaseAnonKey = process.env.SUPABASE_ANON_KEY || process.env.VITE_SUPABASE_ANON_KEY || '';
    const rpcSecret = process.env.LICENSE_RPC_SECRET || '';
    const privateKeyPem = process.env.LICENSE_PRIVATE_KEY || '';

    if (!supabaseUrl || !supabaseAnonKey || !rpcSecret) {
      return res.status(500).json({ error: 'Licensing server is not fully configured' });
    }

    const body = parseBody(req);
    if (!body) {
      return res.status(400).json({ error: 'Invalid JSON body' });
    }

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
    } = body;

    const clientIp = getClientIp(req);
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    // 1) Lightweight non-blocking trial telemetry
    if (action === 'trial_ping') {
      const { data: rpcRes, error: rpcErr } = await supabase.rpc('rpc_trial_ping', {
        p_secret: rpcSecret,
        p_hardware_id: hardware_id || null,
        p_machine_guid: machine_guid || null,
        p_install_uuid: install_uuid || null,
        p_device_name: device_name || null,
        p_platform: platform || null,
        p_flavor: flavor || 'base',
        p_app_version: app_version || null,
        p_trial_days: Number(trial_days) || 7,
        p_expires_at: trialExpiresAt || null,
        p_client_ip: clientIp,
      });

      if (rpcErr) {
        console.error('rpc_trial_ping error:', rpcErr.message);
        return res.status(500).json({ error: 'Database error during trial ping' });
      }
      const status = rpcRes?.http_status || 500;
      if (status !== 200) {
        return res.status(status).json({ error: rpcRes?.error || 'Trial ping rejected' });
      }
      return res.status(200).json({
        status: 'recorded',
        trial_id: rpcRes.trial_id,
        server_time: rpcRes.server_time,
      });
    }

    // 2) License activate / checkin via atomic SECURITY DEFINER RPC
    const { data: rpcRes, error: rpcErr } = await supabase.rpc('rpc_license_checkin', {
      p_secret: rpcSecret,
      p_action: action,
      p_license_key: license_key || null,
      p_hardware_id: hardware_id || null,
      p_machine_guid: machine_guid || null,
      p_install_uuid: install_uuid || null,
      p_device_name: device_name || null,
      p_platform: platform || null,
      p_flavor: flavor || null,
      p_app_version: app_version || null,
      p_active_users: Number(active_users_count) || 1,
      p_client_ip: clientIp,
    });

    if (rpcErr) {
      console.error('rpc_license_checkin error:', rpcErr.message);
      return res.status(500).json({ error: 'Database error during license check' });
    }

    const httpStatus = rpcRes?.http_status || 500;
    if (httpStatus !== 200) {
      const payload = { error: rpcRes?.error || 'License rejected' };
      if (rpcRes?.suspended_reason) payload.suspended_reason = rpcRes.suspended_reason;
      if (rpcRes?.license_expires_at) payload.license_expires_at = rpcRes.license_expires_at;
      return res.status(httpStatus).json(payload);
    }

    if (!privateKeyPem) {
      return res.status(500).json({ error: 'LICENSE_PRIVATE_KEY is not configured' });
    }

    const license = rpcRes.license;
    const now = new Date(rpcRes.server_time || Date.now());
    const normalizedPem = privateKeyPem.replace(/\\n/g, '\n').replace(/\r\n/g, '\n').trim();
    const privateKey = await importPKCS8(normalizedPem, 'RS256');

    // Compute RS256 lease expiry:
    // - offline_file or lease_days === null -> full subscription term (or +100y for lifetime)
    // - online -> min(now + lease_days, license.expires_at)
    const leaseDays =
      license.license_mode === 'offline_file'
        ? null
        : license.lease_days === null || license.lease_days === undefined
          ? 30
          : Number(license.lease_days);

    let leaseExpiry =
      leaseDays && leaseDays > 0
        ? new Date(now.getTime() + leaseDays * 86400_000)
        : new Date(now.getTime() + 36500 * 86400_000);

    if (license.expires_at) {
      const licenseExpiryDate = new Date(license.expires_at);
      if (licenseExpiryDate < leaseExpiry) {
        leaseExpiry = licenseExpiryDate;
      }
    }

    const daysRemaining = license.expires_at
      ? Math.max(0, Math.ceil((new Date(license.expires_at).getTime() - now.getTime()) / 86400_000))
      : null;

    const jwt = await new SignJWT({
      license_key: license.license_key,
      hardware_id: hardware_id || null,
      machine_guid: machine_guid || null,
      install_uuid: install_uuid || null,
      plan: license.plan,
      features: Array.isArray(license.features) ? license.features : [],
      max_users: Number(license.max_users) || 3,
      flavor: license.flavor || 'base',
      license_mode: license.license_mode || 'online',
      customer_name: license.customer_name || null,
      license_expires_at: license.expires_at || null,
      status: 'active',
    })
      .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
      .setIssuedAt(Math.floor(now.getTime() / 1000))
      .setExpirationTime(Math.floor(leaseExpiry.getTime() / 1000))
      .sign(privateKey);

    return res.status(200).json({
      status: 'success',
      lease_token: jwt,
      expires_at: leaseExpiry.toISOString(),
      license_expires_at: license.expires_at || null,
      days_remaining: daysRemaining,
      server_time: now.toISOString(),
    });
  } catch (err) {
    console.error('license API error:', err);
    return res.status(500).json({ error: err?.message || 'Internal server error' });
  }
}
