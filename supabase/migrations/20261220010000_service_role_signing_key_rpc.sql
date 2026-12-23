-- Service-role-only helper to fetch the RS256 signing private key stored in private.server_config.
-- PUBLIC, anon, and authenticated roles are explicitly revoked; only Edge Functions using
-- SUPABASE_SERVICE_ROLE_KEY can call this RPC.

CREATE OR REPLACE FUNCTION public.rpc_get_signing_key()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = private
AS $$
    SELECT value
    FROM private.server_config
    WHERE key = 'license_private_key'
    LIMIT 1;
$$;

REVOKE ALL ON FUNCTION public.rpc_get_signing_key() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.rpc_get_signing_key() TO service_role;
