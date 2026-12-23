import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { SignJWT, importPKCS8 } from "https://esm.sh/jose@5.9.6";

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

// deno-lint-ignore no-explicit-any
async function loadSigningKey(supabase: any): Promise<string> {
  const envKey = Deno.env.get('LICENSE_PRIVATE_KEY');
  if (envKey && envKey.trim().length > 0) {
    return envKey.replace(/\\n/g, '\n').replace(/\r\n/g, '\n').trim();
  }
  const { data, error } = await supabase.rpc('rpc_get_signing_key');
  if (error || !data) {
    throw new Error('LICENSE_PRIVATE_KEY is not configured');
  }
  return String(data).replace(/\\n/g, '\n').replace(/\r\n/g, '\n').trim();
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return json({ error: 'Method not allowed' }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    const supabase = createClient(supabaseUrl, supabaseServiceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const authHeader = req.headers.get('authorization') ?? '';
    const token = authHeader.replace(/^Bearer\s+/i, '').trim();
    if (!token) {
      return json({ error: 'Missing Authorization token' }, 401);
    }

    const { data: userData, error: userErr } = await supabase.auth.getUser(token);
    if (userErr || !userData?.user) {
      return json({ error: 'Invalid session' }, 401);
    }

    const { data: adminRow } = await supabase
      .from('admin_users')
      .select('user_id')
      .eq('user_id', userData.user.id)
      .maybeSingle();

    if (!adminRow) {
      return json({ error: 'Admin access required' }, 403);
    }

    const body = await req.json();
    const { license_id, hardware_id, machine_guid, install_uuid, device_name } = body ?? {};
    if (!license_id) {
      return json({ error: 'license_id is required' }, 400);
    }

    const normHw = hardware_id ? String(hardware_id).trim() || null : null;
    const normMg = machine_guid ? String(machine_guid).trim() || null : null;
    const normIu = install_uuid ? String(install_uuid).trim() || null : null;

    if (!normHw && !normMg && !normIu) {
      return json({ error: 'hardware_id, machine_guid, or install_uuid is required' }, 400);
    }

    const { data: license, error: licErr } = await supabase
      .from('licenses')
      .select('*')
      .eq('id', license_id)
      .single();

    if (licErr || !license) {
      return json({ error: 'License not found' }, 404);
    }

    const now = new Date();
    // Stamp activated_at and start the countdown atomically if not yet started
    if (!license.activated_at) {
      const computedExpiresAt = !license.expires_at && Number(license.duration_minutes) > 0
        ? new Date(now.getTime() + Number(license.duration_minutes) * 60_000).toISOString()
        : license.expires_at;
      const { data: stamped } = await supabase
        .from('licenses')
        .update({
          activated_at: now.toISOString(),
          ...(computedExpiresAt && !license.expires_at ? { expires_at: computedExpiresAt } : {}),
        })
        .eq('id', license.id)
        .is('activated_at', null)
        .select('*')
        .maybeSingle();
      if (stamped) {
        Object.assign(license, stamped);
      } else {
        const { data: refreshed } = await supabase
          .from('licenses')
          .select('*')
          .eq('id', license.id)
          .single();
        if (refreshed) Object.assign(license, refreshed);
      }
    }

    const { data: devices } = await supabase
      .from('devices')
      .select('*')
      .eq('license_id', license.id);

    let dev = devices?.find((d) =>
      (normHw && d.hardware_id === normHw) ||
      (normMg && d.machine_guid === normMg) ||
      (normIu && d.install_uuid === normIu)
    );

    if (dev) {
      await supabase.from('devices').update({
        hardware_id: normHw ?? dev.hardware_id,
        machine_guid: normMg ?? dev.machine_guid,
        install_uuid: normIu ?? dev.install_uuid,
        device_name: device_name || dev.device_name,
        status: 'active',
        last_seen: now.toISOString(),
      }).eq('id', dev.id);
    } else {
      const activeCount = (devices ?? []).filter((d) => d.status === 'active').length;
      if (activeCount >= Math.max(1, license.max_devices || 1)) {
        return json(
          { error: 'Device limit reached. Unbind an existing device or increase max_devices first.' },
          409,
        );
      }
      const { data: inserted, error: insertErr } = await supabase
        .from('devices')
        .insert({
          license_id: license.id,
          hardware_id: normHw,
          machine_guid: normMg,
          install_uuid: normIu,
          device_name: device_name || 'Offline Device',
          platform: 'windows',
          flavor: license.flavor || 'base',
          status: 'active',
        })
        .select()
        .single();
      if (insertErr) throw insertErr;
      dev = inserted;
    }

    await supabase.from('license_events').insert({
      license_id: license.id,
      device_id: dev.id,
      event_type: 'issue_offline_file',
      payload: { issued_by: userData.user.id, hardware_id: normHw, device_name: dev.device_name },
    });

    const privateKeyPem = await loadSigningKey(supabase);
    const privateKey = await importPKCS8(privateKeyPem, 'RS256');

    const leaseExpiry = license.expires_at
      ? new Date(license.expires_at)
      : new Date(now.getTime() + 36500 * 86400_000);

    const jwt = await new SignJWT({
      license_key: license.license_key,
      hardware_id: normHw ?? dev.hardware_id ?? null,
      machine_guid: normMg ?? dev.machine_guid ?? null,
      install_uuid: normIu ?? dev.install_uuid ?? null,
      plan: license.plan,
      features: Array.isArray(license.features) ? license.features : [],
      max_users: Number(license.max_users) || 3,
      flavor: license.flavor ?? 'base',
      license_mode: 'offline_file',
      customer_name: license.customer_name ?? null,
      license_expires_at: license.expires_at,
      status: 'active',
    })
      .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
      .setIssuedAt(Math.floor(now.getTime() / 1000))
      .setExpirationTime(Math.floor(leaseExpiry.getTime() / 1000))
      .sign(privateKey);

    const safeName = String(license.customer_name || license.license_key)
      .replace(/[^a-zA-Z0-9\u0600-\u06FF_-]+/g, '_')
      .slice(0, 40);

    return json({
      status: 'success',
      filename: `${safeName}_${license.license_key}.madarlicense`,
      envelope: {
        madar_license_envelope: 'v1',
        lease: jwt,
      },
    });
  } catch (error: unknown) {
    const message = error instanceof Error ? error.message : String(error);
    console.error(message);
    return json({ error: message }, 500);
  }
});
