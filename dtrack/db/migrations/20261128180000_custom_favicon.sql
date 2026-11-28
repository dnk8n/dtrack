-- migrate:up
-- Custom favicon: a power user can upload a PNG or ICO that replaces the
-- UI's built-in favicon.png. It lives in the database (not on the UI
-- container's disk) so it survives image updates and is included in backups.
--
--   GET  /rpc/favicon          anyone; the image, or 404 when none is set
--   POST /rpc/set_favicon      power only; {"image": "<base64>"}
--   POST /rpc/clear_favicon    power only; back to the built-in favicon
--
-- The UI's nginx serves /favicon.png from GET /rpc/favicon and falls back to
-- the built-in file on any error (dtrack/ui/nginx.conf).

-- At most one row: the primary key can only be true.
CREATE TABLE internal.favicon (
    id boolean PRIMARY KEY DEFAULT true CHECK (id),
    media_type text NOT NULL,
    content bytea NOT NULL,
    updated_at timestamptz NOT NULL DEFAULT now(),
    -- 64 KiB is plenty for a favicon and keeps the row (and backups) small.
    CONSTRAINT favicon_size CHECK (octet_length(content) BETWEEN 1 AND 65536),
    -- The type is derived from the file's signature, never trusted from the
    -- client. SVG is deliberately not allowed: it can carry scripts, and
    -- /favicon.png is served from the application's own origin.
    CONSTRAINT favicon_signature CHECK (
        (media_type = 'image/png'
            AND substring(content FROM 1 FOR 8) = '\x89504e470d0a1a0a'::bytea)
        OR (media_type = 'image/x-icon'
            AND substring(content FROM 1 FOR 4) = '\x00000100'::bytea)
    )
);

-- The schema's default privileges give basic full DML on new internal
-- tables; only power may write this one. Reads go through api.favicon().
REVOKE ALL ON internal.favicon FROM basic;
GRANT SELECT, INSERT, UPDATE, DELETE ON internal.favicon TO power;

ALTER TABLE internal.favicon ENABLE ROW LEVEL SECURITY;
CREATE POLICY favicon_power_policy ON internal.favicon
    USING (pg_has_role('power', 'MEMBER'))
    WITH CHECK (pg_has_role('power', 'MEMBER'));

-- Keep the image bytes out of the audit log; who changed it, and when, is
-- still recorded through the other columns.
SELECT cyanaudit.fn_update_audit_fields('internal');
UPDATE cyanaudit.tb_audit_field
SET enabled = false
WHERE table_schema = 'internal' AND table_name = 'favicon' AND column_name = 'content';

-- PostgREST media type handler: a function returning this domain may answer
-- with any Content-Type, which api.favicon() sets per image.
CREATE DOMAIN api."*/*" AS bytea;

CREATE FUNCTION api.favicon () RETURNS api."*/*"
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    f record;
BEGIN
    SELECT media_type, content INTO f FROM internal.favicon;
    IF NOT FOUND THEN
        RAISE SQLSTATE 'PT404' USING MESSAGE = 'No custom favicon is set';
    END IF;
    PERFORM set_config('response.headers', json_build_array(
        json_build_object('Content-Type', f.media_type),
        json_build_object('Cache-Control', 'no-cache')
    )::text, true);
    RETURN f.content;
END
$$;

-- Browsers fetch favicons without credentials, so anon must be able to read.
GRANT EXECUTE ON FUNCTION api.favicon () TO anon, basic;

-- Runs as the caller: EXECUTE and the table's privileges both require power.
CREATE FUNCTION api.set_favicon (image text) RETURNS json
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    bytes bytea;
    kind text;
BEGIN
    BEGIN
        bytes := decode(image, 'base64');
    EXCEPTION WHEN invalid_parameter_value THEN
        RAISE invalid_parameter_value USING MESSAGE = 'The favicon must be base64-encoded';
    END;
    IF bytes IS NULL OR octet_length(bytes) = 0 THEN
        RAISE invalid_parameter_value USING MESSAGE = 'The favicon is empty';
    END IF;
    IF octet_length(bytes) > 65536 THEN
        RAISE invalid_parameter_value USING MESSAGE = 'The favicon must be 64 KiB or smaller';
    END IF;
    kind := CASE
        WHEN substring(bytes FROM 1 FOR 8) = '\x89504e470d0a1a0a'::bytea THEN 'image/png'
        WHEN substring(bytes FROM 1 FOR 4) = '\x00000100'::bytea THEN 'image/x-icon'
    END;
    IF kind IS NULL THEN
        RAISE invalid_parameter_value USING MESSAGE = 'The favicon must be a PNG or ICO image';
    END IF;

    INSERT INTO internal.favicon (media_type, content, updated_at)
    VALUES (kind, bytes, now())
    ON CONFLICT (id) DO UPDATE
        SET media_type = EXCLUDED.media_type,
            content = EXCLUDED.content,
            updated_at = EXCLUDED.updated_at;

    RETURN json_build_object('media_type', kind, 'bytes', octet_length(bytes));
END
$$;

CREATE FUNCTION api.clear_favicon () RETURNS void
LANGUAGE sql
SET search_path = pg_catalog, pg_temp
AS $$
    DELETE FROM internal.favicon;
$$;

GRANT EXECUTE ON FUNCTION api.set_favicon (text) TO power;
GRANT EXECUTE ON FUNCTION api.clear_favicon () TO power;

-- migrate:down
DROP FUNCTION api.clear_favicon ();
DROP FUNCTION api.set_favicon (text);
DROP FUNCTION api.favicon ();
DROP DOMAIN api."*/*";
DROP TABLE internal.favicon;
