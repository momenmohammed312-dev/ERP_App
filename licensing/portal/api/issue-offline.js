import { createClient } from '@supabase/supabase-js';
import { SignJWT, importPKCS8 } from 'jose';

function setCors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'authorization, x-client-info, apikey, content-type');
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

    if (!supabaseUrl || !supabaseAnonKey || !rpcSecret || !privateKeyPem) {
      return res.status(500).json({ error: 'Server is not fully configured for offline issuance' });
    }

    const authHeader = req.headers.authorization || '';
    const token = authHeader.replace(/^Bearer\s+/i, '').trim();
    if (!token) {
      return res.status(401).json({ error: 'Authentication required' });
    }

    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: userData, error: userErr } = await supabase.auth.getUser(token);
    if (userErr || !userData?.user) {
      return res.status(401).json({ error: 'Invalid or expired admin session' });
    }

    const body = parseBody(req);
    if (!body) {
      return res.status(400).json({ error: 'Invalid JSON body' });
    }

    const { license_id, hardware_id, machine_guid, install_uuid, device_name } = body;
    if (!license_id) {
      return res.status(400).json({ error: 'license_id is required' });
    }

    const { data: rpcRes, error: rpcErr } = await supabase.rpc('rpc_prepare_offline_issue', {
      p_secret: rpcSecret,
      p_admin_user_id: userData.user.id,
      p_license_id: license_id,
      p_hardware_id: hardware_id || null,
      p_machine_guid: machine_guid || null,
      p_install_uuid: install_uuid || null,
      p_device_name: device_name || null,
    });

    if (rpcErr) {
      console.error('rpc_prepare_offline_issue error:', rpcErr.message);
      return res.status(500).json({ error: 'Database error during offline issuance' });
    }

    const httpStatus = rpcRes?.http_status || 500;
    if (httpStatus !== 200) {
      return res.status(httpStatus).json({ error: rpcRes?.error || 'Offline issue rejected' });
    }

    const license = rpcRes.license;
    const now = new Date(rpcRes.server_time || Date.now());
    const normalizedPem = privateKeyPem.replace(/\\n/g, '\n').replace(/\r\n/g, '\n').trim();
    const privateKey = await importPKCS8(normalizedPem, 'RS256');

    const leaseExpiry = license.expires_at
      ? new Date(license.expires_at)
      : new Date(now.getTime() + 36500 * 86400_000);

    const jwt = await new SignJWT({
      license_key: license.license_key,
      hardware_id: hardware_id ? String(hardware_id).trim() || null : null,
      machine_guid: machine_guid ? String(machine_guid).trim() || null : null,
      install_uuid: install_uuid ? String(install_uuid).trim() || null : null,
      plan: license.plan,
      features: Array.isArray(license.features) ? license.features : [],
      max_users: Number(license.max_users) || 3,
      flavor: license.flavor || 'base',
      license_mode: 'offline_file',
      customer_name: license.customer_name || null,
      license_expires_at: license.expires_at || null,
      status: 'active',
    })
      .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
      .setIssuedAt(Math.floor(now.getTime() / 1000))
      .setExpirationTime(Math.floor(leaseExpiry.getTime() / 1000))
      .sign(privateKey);

    const safeName = String(license.customer_name || license.license_key)
      .replace(/[^a-zA-Z0-9\u0600-\u06FF_-]+/g, '_')
      .slice(0, 40);

    return res.status(200).json({
      status: 'success',
      filename: `${safeName}_${license.license_key}.madarlicense`,
      envelope: {
        madar_license_envelope: 'v1',
        lease: jwt,
      },
    });
  } catch (err) {
    console.error('issue-offline API error:', err);
    return res.status(500).json({ error: err?.message || 'Internal server error' });
  }
}
