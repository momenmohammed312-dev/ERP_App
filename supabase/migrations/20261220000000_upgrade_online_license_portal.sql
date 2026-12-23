-- Upgrade migration for MADAR Hybrid Online + Offline Cloud Licensing Portal (FEAT-051)
-- Append-only & idempotent: safe on both a fresh `madar-licensing` project (after init)
-- and an existing project containing `20261005000000_init_license_system.sql`.

-- 1) Ensure base schema exists if migration runs standalone
CREATE TABLE IF NOT EXISTS public.licenses (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    license_key TEXT UNIQUE NOT NULL,
    customer_name TEXT,
    phone TEXT,
    plan TEXT NOT NULL DEFAULT 'standard',
    features JSONB NOT NULL DEFAULT '[]'::jsonb,
    max_devices INT NOT NULL DEFAULT 1,
    max_transfers INT NOT NULL DEFAULT 1,
    expires_at TIMESTAMPTZ,
    status TEXT NOT NULL DEFAULT 'active',
    source TEXT DEFAULT 'new',
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.devices (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    license_id UUID NOT NULL REFERENCES public.licenses(id) ON DELETE CASCADE,
    machine_guid TEXT,
    install_uuid TEXT,
    device_name TEXT,
    platform TEXT,
    app_version TEXT,
    first_seen TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_seen TIMESTAMPTZ NOT NULL DEFAULT now(),
    status TEXT NOT NULL DEFAULT 'active'
);

CREATE TABLE IF NOT EXISTS public.license_events (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    license_id UUID REFERENCES public.licenses(id) ON DELETE CASCADE,
    device_id UUID REFERENCES public.devices(id) ON DELETE SET NULL,
    event_type TEXT NOT NULL,
    payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2) Extend public.licenses safely (nullable / defaults)
ALTER TABLE public.licenses
    ADD COLUMN IF NOT EXISTS max_users INT NOT NULL DEFAULT 3,
    ADD COLUMN IF NOT EXISTS flavor TEXT NOT NULL DEFAULT 'base',
    ADD COLUMN IF NOT EXISTS license_mode TEXT NOT NULL DEFAULT 'online',
    ADD COLUMN IF NOT EXISTS lease_days INT DEFAULT 30,
    ADD COLUMN IF NOT EXISTS price_paid NUMERIC(12,2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS currency TEXT NOT NULL DEFAULT 'EGP',
    ADD COLUMN IF NOT EXISTS suspended_reason TEXT,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'licenses_status_check'
          AND conrelid = 'public.licenses'::regclass
    ) THEN
        ALTER TABLE public.licenses
            ADD CONSTRAINT licenses_status_check
            CHECK (status IN ('active', 'suspended', 'revoked'));
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'licenses_mode_check'
          AND conrelid = 'public.licenses'::regclass
    ) THEN
        ALTER TABLE public.licenses
            ADD CONSTRAINT licenses_mode_check
            CHECK (license_mode IN ('online', 'offline_file'));
    END IF;
END $$;

CREATE OR REPLACE FUNCTION public.set_licenses_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := now();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_licenses_updated_at ON public.licenses;
CREATE TRIGGER trg_licenses_updated_at
    BEFORE UPDATE ON public.licenses
    FOR EACH ROW
    EXECUTE FUNCTION public.set_licenses_updated_at();

-- 3) Extend public.devices and replace non-partial UNIQUE constraints with partial indexes
ALTER TABLE public.devices
    ADD COLUMN IF NOT EXISTS hardware_id TEXT,
    ADD COLUMN IF NOT EXISTS flavor TEXT,
    ADD COLUMN IF NOT EXISTS active_users_count INT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS last_ip TEXT;

ALTER TABLE public.devices
    DROP CONSTRAINT IF EXISTS devices_license_id_machine_guid_key,
    DROP CONSTRAINT IF EXISTS devices_license_id_install_uuid_key;

CREATE UNIQUE INDEX IF NOT EXISTS devices_license_machine_guid_uq
    ON public.devices (license_id, machine_guid)
    WHERE machine_guid IS NOT NULL AND machine_guid <> '';

CREATE UNIQUE INDEX IF NOT EXISTS devices_license_install_uuid_uq
    ON public.devices (license_id, install_uuid)
    WHERE install_uuid IS NOT NULL AND install_uuid <> '';

CREATE UNIQUE INDEX IF NOT EXISTS devices_license_hardware_id_uq
    ON public.devices (license_id, hardware_id)
    WHERE hardware_id IS NOT NULL AND hardware_id <> '';

-- 4) Trial installations tracking table
CREATE TABLE IF NOT EXISTS public.trial_installations (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    hardware_id TEXT UNIQUE NOT NULL,
    machine_guid TEXT,
    install_uuid TEXT,
    device_name TEXT,
    platform TEXT,
    flavor TEXT NOT NULL DEFAULT 'base',
    app_version TEXT,
    trial_days INT NOT NULL DEFAULT 7,
    first_seen TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_seen TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ,
    last_ip TEXT,
    converted_license_id UUID REFERENCES public.licenses(id) ON DELETE SET NULL,
    notes TEXT
);

-- 5) Admin users table linked to Supabase Auth
CREATE TABLE IF NOT EXISTS public.admin_users (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT,
    role TEXT NOT NULL DEFAULT 'admin',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 6) Performance indexes (FKs + common dashboard filters)
CREATE INDEX IF NOT EXISTS idx_licenses_expires_status
    ON public.licenses (expires_at, status);
CREATE INDEX IF NOT EXISTS idx_licenses_created_at
    ON public.licenses (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_devices_license_status
    ON public.devices (license_id, status);
CREATE INDEX IF NOT EXISTS idx_devices_last_seen
    ON public.devices (last_seen DESC);
CREATE INDEX IF NOT EXISTS idx_license_events_license_created
    ON public.license_events (license_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_license_events_created
    ON public.license_events (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_trial_installations_expires
    ON public.trial_installations (expires_at);
CREATE INDEX IF NOT EXISTS idx_trial_installations_converted
    ON public.trial_installations (converted_license_id);

-- 7) Strict Row Level Security (RLS)
ALTER TABLE public.licenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.license_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trial_installations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_users ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.licenses, public.devices, public.license_events, public.trial_installations, public.admin_users FROM anon;

CREATE OR REPLACE FUNCTION public.is_license_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.admin_users
        WHERE user_id = auth.uid()
    );
$$;

REVOKE EXECUTE ON FUNCTION public.is_license_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_license_admin() TO authenticated;

DROP POLICY IF EXISTS licenses_admin_all ON public.licenses;
CREATE POLICY licenses_admin_all
    ON public.licenses
    FOR ALL
    TO authenticated
    USING (public.is_license_admin())
    WITH CHECK (public.is_license_admin());

DROP POLICY IF EXISTS devices_admin_all ON public.devices;
CREATE POLICY devices_admin_all
    ON public.devices
    FOR ALL
    TO authenticated
    USING (public.is_license_admin())
    WITH CHECK (public.is_license_admin());

DROP POLICY IF EXISTS license_events_admin_all ON public.license_events;
CREATE POLICY license_events_admin_all
    ON public.license_events
    FOR ALL
    TO authenticated
    USING (public.is_license_admin())
    WITH CHECK (public.is_license_admin());

DROP POLICY IF EXISTS trial_installations_admin_all ON public.trial_installations;
CREATE POLICY trial_installations_admin_all
    ON public.trial_installations
    FOR ALL
    TO authenticated
    USING (public.is_license_admin())
    WITH CHECK (public.is_license_admin());

DROP POLICY IF EXISTS admin_users_self_or_admin_select ON public.admin_users;
CREATE POLICY admin_users_self_or_admin_select
    ON public.admin_users
    FOR SELECT
    TO authenticated
    USING (user_id = auth.uid() OR public.is_license_admin());

-- 8) Private server config schema for Vercel/API secret verification (zero client access)
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS private.server_config (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
REVOKE ALL ON TABLE private.server_config FROM PUBLIC, anon, authenticated;

-- Helper to verify RPC server secret
CREATE OR REPLACE FUNCTION private.verify_rpc_secret(p_secret TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = private
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM private.server_config
        WHERE key = 'rpc_secret'
          AND length(value) >= 32
          AND value = p_secret
    );
$$;
REVOKE ALL ON FUNCTION private.verify_rpc_secret(TEXT) FROM PUBLIC, anon, authenticated;

-- 9) Atomic Server RPC: activate / checkin
CREATE OR REPLACE FUNCTION public.rpc_license_checkin(
    p_secret TEXT,
    p_action TEXT,
    p_license_key TEXT,
    p_hardware_id TEXT DEFAULT NULL,
    p_machine_guid TEXT DEFAULT NULL,
    p_install_uuid TEXT DEFAULT NULL,
    p_device_name TEXT DEFAULT NULL,
    p_platform TEXT DEFAULT NULL,
    p_flavor TEXT DEFAULT NULL,
    p_app_version TEXT DEFAULT NULL,
    p_active_users INT DEFAULT 1,
    p_client_ip TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
DECLARE
    v_license public.licenses%ROWTYPE;
    v_device public.devices%ROWTYPE;
    v_active_count INT;
    v_norm_hw TEXT := NULLIF(BTRIM(COALESCE(p_hardware_id, '')), '');
    v_norm_mg TEXT := NULLIF(BTRIM(COALESCE(p_machine_guid, '')), '');
    v_norm_iu TEXT := NULLIF(BTRIM(COALESCE(p_install_uuid, '')), '');
    v_now TIMESTAMPTZ := now();
BEGIN
    IF NOT private.verify_rpc_secret(p_secret) THEN
        RETURN jsonb_build_object('http_status', 401, 'error', 'Unauthorized');
    END IF;

    IF p_license_key IS NULL OR BTRIM(p_license_key) = '' THEN
        RETURN jsonb_build_object('http_status', 400, 'error', 'License key is required');
    END IF;

    SELECT * INTO v_license
    FROM public.licenses
    WHERE license_key = BTRIM(p_license_key)
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('http_status', 404, 'error', 'Invalid license key');
    END IF;

    IF v_license.status <> 'active' THEN
        INSERT INTO public.license_events (license_id, device_id, event_type, payload)
        VALUES (
            v_license.id,
            NULL,
            'reject',
            jsonb_build_object(
                'reason', 'license_' || v_license.status,
                'action', COALESCE(p_action, 'checkin'),
                'hardware_id', v_norm_hw,
                'machine_guid', v_norm_mg,
                'ip', p_client_ip
            )
        );
        RETURN jsonb_build_object(
            'http_status', 403,
            'error', 'License is ' || v_license.status,
            'suspended_reason', v_license.suspended_reason
        );
    END IF;

    IF v_license.expires_at IS NOT NULL AND v_license.expires_at < v_now THEN
        INSERT INTO public.license_events (license_id, device_id, event_type, payload)
        VALUES (
            v_license.id,
            NULL,
            'reject',
            jsonb_build_object(
                'reason', 'license_expired',
                'action', COALESCE(p_action, 'checkin'),
                'hardware_id', v_norm_hw,
                'ip', p_client_ip
            )
        );
        RETURN jsonb_build_object(
            'http_status', 403,
            'error', 'License expired',
            'license_expires_at', v_license.expires_at
        );
    END IF;

    -- Match device by hardware_id OR machine_guid OR install_uuid
    SELECT * INTO v_device
    FROM public.devices
    WHERE license_id = v_license.id
      AND (
          (v_norm_hw IS NOT NULL AND hardware_id = v_norm_hw)
          OR (v_norm_mg IS NOT NULL AND machine_guid = v_norm_mg)
          OR (v_norm_iu IS NOT NULL AND install_uuid = v_norm_iu)
      )
    ORDER BY (status = 'active') DESC, last_seen DESC
    LIMIT 1;

    IF FOUND THEN
        IF v_device.status <> 'active' THEN
            INSERT INTO public.license_events (license_id, device_id, event_type, payload)
            VALUES (
                v_license.id,
                v_device.id,
                'reject',
                jsonb_build_object('reason', 'device_blocked', 'hardware_id', v_norm_hw, 'ip', p_client_ip)
            );
            RETURN jsonb_build_object('http_status', 403, 'error', 'Device blocked');
        END IF;

        UPDATE public.devices
        SET last_seen = v_now,
            hardware_id = COALESCE(v_norm_hw, hardware_id),
            machine_guid = COALESCE(v_norm_mg, machine_guid),
            install_uuid = COALESCE(v_norm_iu, install_uuid),
            device_name = COALESCE(NULLIF(BTRIM(COALESCE(p_device_name, '')), ''), device_name),
            platform = COALESCE(NULLIF(BTRIM(COALESCE(p_platform, '')), ''), platform),
            flavor = COALESCE(NULLIF(BTRIM(COALESCE(p_flavor, '')), ''), flavor),
            app_version = COALESCE(NULLIF(BTRIM(COALESCE(p_app_version, '')), ''), app_version),
            active_users_count = GREATEST(1, COALESCE(p_active_users, active_users_count, 1)),
            last_ip = COALESCE(NULLIF(BTRIM(COALESCE(p_client_ip, '')), ''), last_ip)
        WHERE id = v_device.id
        RETURNING * INTO v_device;

        INSERT INTO public.license_events (license_id, device_id, event_type, payload)
        VALUES (
            v_license.id,
            v_device.id,
            'checkin',
            jsonb_build_object(
                'device_name', v_device.device_name,
                'flavor', v_device.flavor,
                'app_version', v_device.app_version,
                'active_users', v_device.active_users_count,
                'ip', p_client_ip
            )
        );
    ELSE
        SELECT COUNT(*) INTO v_active_count
        FROM public.devices
        WHERE license_id = v_license.id AND status = 'active';

        IF v_active_count >= GREATEST(1, v_license.max_devices) THEN
            INSERT INTO public.license_events (license_id, device_id, event_type, payload)
            VALUES (
                v_license.id,
                NULL,
                'reject',
                jsonb_build_object(
                    'reason', 'device_limit_reached',
                    'hardware_id', v_norm_hw,
                    'machine_guid', v_norm_mg,
                    'active_devices', v_active_count,
                    'max_devices', v_license.max_devices,
                    'ip', p_client_ip
                )
            );
            RETURN jsonb_build_object(
                'http_status', 403,
                'error', 'Device limit reached for this license. Contact support to transfer.'
            );
        END IF;

        INSERT INTO public.devices (
            license_id, hardware_id, machine_guid, install_uuid,
            device_name, platform, flavor, app_version,
            active_users_count, last_ip, first_seen, last_seen, status
        )
        VALUES (
            v_license.id,
            v_norm_hw,
            v_norm_mg,
            v_norm_iu,
            NULLIF(BTRIM(COALESCE(p_device_name, '')), ''),
            NULLIF(BTRIM(COALESCE(p_platform, '')), ''),
            COALESCE(NULLIF(BTRIM(COALESCE(p_flavor, '')), ''), v_license.flavor),
            NULLIF(BTRIM(COALESCE(p_app_version, '')), ''),
            GREATEST(1, COALESCE(p_active_users, 1)),
            NULLIF(BTRIM(COALESCE(p_client_ip, '')), ''),
            v_now,
            v_now,
            'active'
        )
        RETURNING * INTO v_device;

        INSERT INTO public.license_events (license_id, device_id, event_type, payload)
        VALUES (
            v_license.id,
            v_device.id,
            'activate',
            jsonb_build_object(
                'device_name', v_device.device_name,
                'hardware_id', v_device.hardware_id,
                'flavor', v_device.flavor,
                'app_version', v_device.app_version,
                'ip', p_client_ip
            )
        );
    END IF;

    RETURN jsonb_build_object(
        'http_status', 200,
        'license', to_jsonb(v_license),
        'device_id', v_device.id,
        'server_time', v_now
    );
END;
$$;

REVOKE EXECUTE ON FUNCTION public.rpc_license_checkin(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.rpc_license_checkin(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, TEXT) TO anon, authenticated;

-- 10) Atomic Server RPC: lightweight trial installation telemetry
CREATE OR REPLACE FUNCTION public.rpc_trial_ping(
    p_secret TEXT,
    p_hardware_id TEXT,
    p_machine_guid TEXT DEFAULT NULL,
    p_install_uuid TEXT DEFAULT NULL,
    p_device_name TEXT DEFAULT NULL,
    p_platform TEXT DEFAULT NULL,
    p_flavor TEXT DEFAULT 'base',
    p_app_version TEXT DEFAULT NULL,
    p_trial_days INT DEFAULT 7,
    p_expires_at TIMESTAMPTZ DEFAULT NULL,
    p_client_ip TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
DECLARE
    v_norm_hw TEXT := NULLIF(BTRIM(COALESCE(p_hardware_id, '')), '');
    v_now TIMESTAMPTZ := now();
    v_trial_id UUID;
BEGIN
    IF NOT private.verify_rpc_secret(p_secret) THEN
        RETURN jsonb_build_object('http_status', 401, 'error', 'Unauthorized');
    END IF;

    IF v_norm_hw IS NULL THEN
        RETURN jsonb_build_object('http_status', 400, 'error', 'hardware_id is required');
    END IF;

    INSERT INTO public.trial_installations (
        hardware_id, machine_guid, install_uuid, device_name, platform,
        flavor, app_version, trial_days, first_seen, last_seen, expires_at, last_ip
    )
    VALUES (
        v_norm_hw,
        NULLIF(BTRIM(COALESCE(p_machine_guid, '')), ''),
        NULLIF(BTRIM(COALESCE(p_install_uuid, '')), ''),
        NULLIF(BTRIM(COALESCE(p_device_name, '')), ''),
        NULLIF(BTRIM(COALESCE(p_platform, '')), ''),
        COALESCE(NULLIF(BTRIM(COALESCE(p_flavor, '')), ''), 'base'),
        NULLIF(BTRIM(COALESCE(p_app_version, '')), ''),
        GREATEST(1, COALESCE(p_trial_days, 7)),
        v_now,
        v_now,
        COALESCE(p_expires_at, v_now + make_interval(days => GREATEST(1, COALESCE(p_trial_days, 7)))),
        NULLIF(BTRIM(COALESCE(p_client_ip, '')), '')
    )
    ON CONFLICT (hardware_id) DO UPDATE SET
        machine_guid = COALESCE(NULLIF(BTRIM(COALESCE(EXCLUDED.machine_guid, '')), ''), public.trial_installations.machine_guid),
        install_uuid = COALESCE(NULLIF(BTRIM(COALESCE(EXCLUDED.install_uuid, '')), ''), public.trial_installations.install_uuid),
        device_name = COALESCE(NULLIF(BTRIM(COALESCE(EXCLUDED.device_name, '')), ''), public.trial_installations.device_name),
        platform = COALESCE(NULLIF(BTRIM(COALESCE(EXCLUDED.platform, '')), ''), public.trial_installations.platform),
        flavor = COALESCE(NULLIF(BTRIM(COALESCE(EXCLUDED.flavor, '')), ''), public.trial_installations.flavor),
        app_version = COALESCE(NULLIF(BTRIM(COALESCE(EXCLUDED.app_version, '')), ''), public.trial_installations.app_version),
        last_seen = v_now,
        expires_at = COALESCE(public.trial_installations.expires_at, EXCLUDED.expires_at),
        last_ip = COALESCE(NULLIF(BTRIM(COALESCE(EXCLUDED.last_ip, '')), ''), public.trial_installations.last_ip)
    RETURNING id INTO v_trial_id;

    RETURN jsonb_build_object(
        'http_status', 200,
        'status', 'recorded',
        'trial_id', v_trial_id,
        'server_time', v_now
    );
END;
$$;

REVOKE EXECUTE ON FUNCTION public.rpc_trial_ping(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, TIMESTAMPTZ, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.rpc_trial_ping(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, TIMESTAMPTZ, TEXT) TO anon, authenticated;

-- 11) Atomic Admin RPC: prepare & log offline .madarlicense issuance
CREATE OR REPLACE FUNCTION public.rpc_prepare_offline_issue(
    p_secret TEXT,
    p_admin_user_id UUID,
    p_license_id UUID,
    p_hardware_id TEXT DEFAULT NULL,
    p_machine_guid TEXT DEFAULT NULL,
    p_install_uuid TEXT DEFAULT NULL,
    p_device_name TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
DECLARE
    v_license public.licenses%ROWTYPE;
    v_device public.devices%ROWTYPE;
    v_norm_hw TEXT := NULLIF(BTRIM(COALESCE(p_hardware_id, '')), '');
    v_norm_mg TEXT := NULLIF(BTRIM(COALESCE(p_machine_guid, '')), '');
    v_norm_iu TEXT := NULLIF(BTRIM(COALESCE(p_install_uuid, '')), '');
    v_active_count INT;
    v_now TIMESTAMPTZ := now();
BEGIN
    IF NOT private.verify_rpc_secret(p_secret) THEN
        RETURN jsonb_build_object('http_status', 401, 'error', 'Unauthorized');
    END IF;

    IF p_admin_user_id IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.admin_users WHERE user_id = p_admin_user_id
    ) THEN
        RETURN jsonb_build_object('http_status', 403, 'error', 'Admin access required');
    END IF;

    SELECT * INTO v_license
    FROM public.licenses
    WHERE id = p_license_id
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('http_status', 404, 'error', 'License not found');
    END IF;

    IF v_norm_hw IS NULL AND v_norm_mg IS NULL AND v_norm_iu IS NULL THEN
        RETURN jsonb_build_object('http_status', 400, 'error', 'At least one device identifier (hardware_id, machine_guid, or install_uuid) is required');
    END IF;

    -- Match or register the device under this license
    SELECT * INTO v_device
    FROM public.devices
    WHERE license_id = v_license.id
      AND (
          (v_norm_hw IS NOT NULL AND hardware_id = v_norm_hw)
          OR (v_norm_mg IS NOT NULL AND machine_guid = v_norm_mg)
          OR (v_norm_iu IS NOT NULL AND install_uuid = v_norm_iu)
      )
    ORDER BY (status = 'active') DESC, last_seen DESC
    LIMIT 1;

    IF FOUND THEN
        UPDATE public.devices
        SET hardware_id = COALESCE(v_norm_hw, hardware_id),
            machine_guid = COALESCE(v_norm_mg, machine_guid),
            install_uuid = COALESCE(v_norm_iu, install_uuid),
            device_name = COALESCE(NULLIF(BTRIM(COALESCE(p_device_name, '')), ''), device_name),
            status = 'active',
            last_seen = v_now
        WHERE id = v_device.id
        RETURNING * INTO v_device;
    ELSE
        SELECT COUNT(*) INTO v_active_count
        FROM public.devices
        WHERE license_id = v_license.id AND status = 'active';

        IF v_active_count >= GREATEST(1, v_license.max_devices) THEN
            RETURN jsonb_build_object(
                'http_status', 409,
                'error', 'Device limit reached for this license. Unbind an old device or increase max_devices first.'
            );
        END IF;

        INSERT INTO public.devices (
            license_id, hardware_id, machine_guid, install_uuid,
            device_name, platform, flavor, first_seen, last_seen, status
        )
        VALUES (
            v_license.id,
            v_norm_hw,
            v_norm_mg,
            v_norm_iu,
            COALESCE(NULLIF(BTRIM(COALESCE(p_device_name, '')), ''), 'Offline Device'),
            'windows',
            v_license.flavor,
            v_now,
            v_now,
            'active'
        )
        RETURNING * INTO v_device;
    END IF;

    INSERT INTO public.license_events (license_id, device_id, event_type, payload)
    VALUES (
        v_license.id,
        v_device.id,
        'issue_offline_file',
        jsonb_build_object(
            'issued_by', p_admin_user_id,
            'hardware_id', v_norm_hw,
            'machine_guid', v_norm_mg,
            'install_uuid', v_norm_iu,
            'device_name', v_device.device_name
        )
    );

    RETURN jsonb_build_object(
        'http_status', 200,
        'license', to_jsonb(v_license),
        'device_id', v_device.id,
        'server_time', v_now
    );
END;
$$;

REVOKE EXECUTE ON FUNCTION public.rpc_prepare_offline_issue(TEXT, UUID, UUID, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.rpc_prepare_offline_issue(TEXT, UUID, UUID, TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
