-- Start license expiry countdown on first activation instead of issuance date.
-- Append-only migration: never modifies prior migrations.

ALTER TABLE public.licenses
    ADD COLUMN IF NOT EXISTS duration_minutes INT,
    ADD COLUMN IF NOT EXISTS activated_at TIMESTAMPTZ;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'licenses_duration_minutes_positive'
          AND conrelid = 'public.licenses'::regclass
    ) THEN
        ALTER TABLE public.licenses
            ADD CONSTRAINT licenses_duration_minutes_positive
            CHECK (duration_minutes IS NULL OR duration_minutes > 0);
    END IF;
END $$;

-- Update atomic check-in RPC to stamp activated_at and compute expires_at once on first activation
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

    -- Stamp activated_at and start the countdown atomically on first activation
    IF v_license.activated_at IS NULL THEN
        UPDATE public.licenses
        SET activated_at = v_now,
            expires_at = COALESCE(
                expires_at,
                CASE
                    WHEN duration_minutes IS NOT NULL AND duration_minutes > 0
                        THEN v_now + make_interval(mins => duration_minutes)
                    ELSE NULL
                END
            )
        WHERE id = v_license.id
          AND activated_at IS NULL;

        SELECT * INTO v_license
        FROM public.licenses
        WHERE id = v_license.id
        LIMIT 1;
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

-- Update offline issuance RPC to stamp activated_at and compute expires_at once if not yet started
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

    IF v_license.activated_at IS NULL THEN
        UPDATE public.licenses
        SET activated_at = v_now,
            expires_at = COALESCE(
                expires_at,
                CASE
                    WHEN duration_minutes IS NOT NULL AND duration_minutes > 0
                        THEN v_now + make_interval(mins => duration_minutes)
                    ELSE NULL
                END
            )
        WHERE id = v_license.id
          AND activated_at IS NULL;

        SELECT * INTO v_license
        FROM public.licenses
        WHERE id = v_license.id
        LIMIT 1;
    END IF;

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
