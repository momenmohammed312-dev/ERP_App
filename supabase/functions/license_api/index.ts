import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { SignJWT, importPKCS8 } from "https://esm.sh/jose@5.9.6";

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function getClientIp(req: Request): string | null {
  const fwd = req.headers.get('x-forwarded-for');
  if (fwd) return fwd.split(',')[0].trim() || null;
  return req.headers.get('x-real-ip') || null;
}

// deno-lint-ignore no-explicit-any
async function loadSigningKey(supabase: any): Promise<string> {
  const envKey = Deno.env.get('LICENSE_PRIVATE_KEY');
  if (envKey && envKey.trim().length > 0) {
    return envKey.replace(/\\n/g, '\n').replace(/\r\n/g, '\n').trim();
  }
  const { data, error } = await supabase.rpc('rpc_get_signing_key');
  if (error || !data) {
    throw new Error('LICENSE_PRIVATE_KEY is not configured on the server');
  }
  return String(data).replace(/\\n/g, '\n').replace(/\r\n/g, '\n').trim();
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method === 'GET') {
    return json({ ok: true, service: 'madar-licensing-api', timestamp: new Date().toISOString() });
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

    const body = await req.json();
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
      expires_at: trial_expires_at,
    } = body ?? {};

    if (action === 'health') {
      return json({ ok: true, service: 'madar-licensing-api', timestamp: new Date().toISOString() });
    }

    const clientIp = getClientIp(req);

    // Lightweight non-blocking trial telemetry
    if (action === 'trial_ping') {
      if (!hardware_id) {
        return json({ error: 'hardware_id is required' }, 400);
      }
      const now = new Date();
      const days = Math.max(1, Number(trial_days) || 7);
      const fallbackExp = new Date(now.getTime() + days * 86400_000).toISOString();

      const { error } = await supabase
        .from('trial_installations')
        .upsert(
          {
            hardware_id: String(hardware_id).trim(),
            machine_guid: machine_guid || null,
            install_uuid: install_uuid || null,
            device_name: device_name || null,
            platform: platform || null,
            flavor: flavor || 'base',
            app_version: app_version || null,
            trial_days: days,
            last_seen: now.toISOString(),
            expires_at: trial_expires_at || fallbackExp,
            last_ip: clientIp,
          },
          { onConflict: 'hardware_id' },
        );

      if (error) throw error;
      return json({ status: 'recorded', server_time: now.toISOString() });
    }

    if (!license_key || !String(license_key).trim()) {
      return json({ error: 'License key is required' }, 400);
    }

    const cleanKey = String(license_key).trim();
    const normHw = hardware_id ? String(hardware_id).trim() || null : null;
    const normMg = machine_guid ? String(machine_guid).trim() || null : null;
    const normIu = install_uuid ? String(install_uuid).trim() || null : null;

    // 1. Find license
    const { data: license, error: licenseError } = await supabase
      .from('licenses')
      .select('*')
      .eq('license_key', cleanKey)
      .single();

    if (licenseError || !license) {
      return json({ error: 'Invalid license key' }, 404);
    }

    if (license.status !== 'active') {
      await logEvent(supabase, license.id, null, 'reject', {
        reason: `license_${license.status}`,
        action,
        hardware_id: normHw,
        machine_guid: normMg,
        ip: clientIp,
      });
      return json(
        {
          error: `License is ${license.status}`,
          suspended_reason: license.suspended_reason ?? null,
        },
        403,
      );
    }

    const now = new Date();
    // Stamp activated_at and start the countdown atomically on first activation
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

    if (license.expires_at && new Date(license.expires_at) < now) {
      await logEvent(supabase, license.id, null, 'reject', {
        reason: 'license_expired',
        action,
        hardware_id: normHw,
        ip: clientIp,
      });
      return json(
        { error: 'License expired', license_expires_at: license.expires_at },
        403,
      );
    }

    // 2. Match device by hardware_id OR machine_guid OR install_uuid
    const { data: devices } = await supabase
      .from('devices')
      .select('*')
      .eq('license_id', license.id);

    let currentDevice = devices?.find((d) =>
      (normHw && d.hardware_id === normHw) ||
      (normMg && d.machine_guid === normMg) ||
      (normIu && d.install_uuid === normIu)
    );

    if (!currentDevice) {
      const activeDevices = (devices ?? []).filter((d) => d.status === 'active');
      if (activeDevices.length >= Math.max(1, license.max_devices || 1)) {
        await logEvent(supabase, license.id, null, 'reject', {
          reason: 'device_limit_reached',
          hardware_id: normHw,
          machine_guid: normMg,
          ip: clientIp,
        });
        return json(
          { error: 'Device limit reached for this license. Contact support to transfer.' },
          403,
        );
      }

      const { data: newDev, error: newDevError } = await supabase
        .from('devices')
        .insert({
          license_id: license.id,
          hardware_id: normHw,
          machine_guid: normMg,
          install_uuid: normIu,
          device_name: device_name || null,
          platform: platform || null,
          flavor: flavor || license.flavor || 'base',
          app_version: app_version || null,
          active_users_count: Math.max(1, Number(active_users_count) || 1),
          last_ip: clientIp,
        })
        .select()
        .single();

      if (newDevError) throw newDevError;
      currentDevice = newDev;
      await logEvent(supabase, license.id, currentDevice.id, 'activate', {
        device_name,
        hardware_id: normHw,
        flavor: flavor || license.flavor,
        app_version,
        ip: clientIp,
      });
    } else {
      if (currentDevice.status !== 'active') {
        await logEvent(supabase, license.id, currentDevice.id, 'reject', {
          reason: 'device_blocked',
          hardware_id: normHw,
          ip: clientIp,
        });
        return json({ error: 'Device blocked' }, 403);
      }

      await supabase
        .from('devices')
        .update({
          last_seen: now.toISOString(),
          hardware_id: normHw ?? currentDevice.hardware_id,
          machine_guid: normMg ?? currentDevice.machine_guid,
          install_uuid: normIu ?? currentDevice.install_uuid,
          device_name: device_name || currentDevice.device_name,
          platform: platform || currentDevice.platform,
          flavor: flavor || currentDevice.flavor,
          app_version: app_version || currentDevice.app_version,
          active_users_count: Math.max(1, Number(active_users_count) || currentDevice.active_users_count || 1),
          last_ip: clientIp ?? currentDevice.last_ip,
        })
        .eq('id', currentDevice.id);

      await logEvent(supabase, license.id, currentDevice.id, 'checkin', {
        device_name: device_name || currentDevice.device_name,
        flavor: flavor || currentDevice.flavor,
        app_version,
        active_users: Math.max(1, Number(active_users_count) || 1),
        ip: clientIp,
      });
    }

    // 3. Sign RS256 Lease JWT
    const privateKeyPem = await loadSigningKey(supabase);
    const privateKey = await importPKCS8(privateKeyPem, 'RS256');

    const leaseDays = license.license_mode === 'offline_file'
      ? null
      : (license.lease_days === null || license.lease_days === undefined ? 30 : Number(license.lease_days));

    let leaseExpiry = leaseDays && leaseDays > 0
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
      hardware_id: normHw ?? currentDevice.hardware_id ?? null,
      machine_guid: normMg ?? currentDevice.machine_guid ?? null,
      install_uuid: normIu ?? currentDevice.install_uuid ?? null,
      plan: license.plan,
      features: Array.isArray(license.features) ? license.features : [],
      max_users: Number(license.max_users) || 3,
      flavor: license.flavor ?? 'base',
      license_mode: license.license_mode ?? 'online',
      customer_name: license.customer_name ?? null,
      license_expires_at: license.expires_at,
      status: 'active',
    })
      .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
      .setIssuedAt(Math.floor(now.getTime() / 1000))
      .setExpirationTime(Math.floor(leaseExpiry.getTime() / 1000))
      .sign(privateKey);

    return json({
      status: 'success',
      lease_token: jwt,
      expires_at: leaseExpiry.toISOString(),
      license_expires_at: license.expires_at,
      activated_at: license.activated_at,
      days_remaining: daysRemaining,
      server_time: now.toISOString(),
    });
  } catch (error: unknown) {
    const message = error instanceof Error ? error.message : String(error);
    console.error(message);
    return json({ error: message }, 500);
  }
});

async function logEvent(
  // deno-lint-ignore no-explicit-any
  supabase: any,
  license_id: string,
  device_id: string | null,
  event_type: string,
  payload: Record<string, unknown>,
) {
  await supabase.from('license_events').insert({
    license_id,
    device_id,
    event_type,
    payload,
  });
}
