-- Custom favicon: storage, validation and who may change it.
-- Test case ids: docs/development/test-cases.md
BEGIN;

SELECT plan(19);

-- A 1×1 PNG, and the 4-byte ICO signature followed by filler (only the
-- signature is checked).
CREATE TEMP TABLE img AS SELECT
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC'::text AS png,
    encode('\x0000010001001010'::bytea, 'base64') AS ico;
GRANT SELECT ON img TO PUBLIC;

-- TC-FAV-001: storage and API functions exist
SELECT has_table('internal', 'favicon', 'TC-FAV-001: internal.favicon exists');
SELECT has_function('api', 'favicon', 'TC-FAV-001: api.favicon exists');
SELECT has_function('api', 'set_favicon', ARRAY['text'], 'TC-FAV-001: api.set_favicon exists');
SELECT has_function('api', 'clear_favicon', 'TC-FAV-001: api.clear_favicon exists');

-- TC-FAV-002: only power may change the favicon; anyone may read it
SELECT ok(has_function_privilege('anon', 'api.favicon()', 'EXECUTE'),
    'TC-FAV-002: anon can read the favicon (browsers send no credentials)');
SELECT ok(NOT has_function_privilege('anon', 'api.set_favicon(text)', 'EXECUTE'),
    'TC-FAV-002: anon cannot set the favicon');
SELECT ok(NOT has_function_privilege('basic', 'api.set_favicon(text)', 'EXECUTE'),
    'TC-FAV-002: basic cannot set the favicon');
SELECT ok(NOT has_function_privilege('basic', 'api.clear_favicon()', 'EXECUTE'),
    'TC-FAV-002: basic cannot clear the favicon');
SELECT ok(NOT has_table_privilege('basic', 'internal.favicon', 'INSERT,UPDATE,DELETE'),
    'TC-FAV-002: basic cannot write internal.favicon directly');
SELECT ok(has_function_privilege('power', 'api.set_favicon(text)', 'EXECUTE'),
    'TC-FAV-002: power can set the favicon');

-- TC-FAV-003: with none set, api.favicon() answers 404 (PostgREST PT404)
DELETE FROM internal.favicon;
SELECT throws_ok($$SELECT api.favicon()$$, 'PT404', NULL,
    'TC-FAV-003: no custom favicon raises PT404');

-- TC-FAV-004: a power user uploads a PNG; the type comes from its signature
SELECT auth.create_user('fav.power@example.com');
SELECT auth.grant_power('fav.power@example.com');
SET ROLE "fav.power@example.com";
SELECT is((api.set_favicon((SELECT png FROM img)) ->> 'media_type'), 'image/png',
    'TC-FAV-004: PNG accepted as image/png');
RESET ROLE;
SELECT is(api.favicon()::bytea, decode((SELECT png FROM img), 'base64'),
    'TC-FAV-004: api.favicon() returns the uploaded bytes');

-- TC-FAV-005: an ICO replaces it (one row only)
SET ROLE "fav.power@example.com";
SELECT is((api.set_favicon((SELECT ico FROM img)) ->> 'media_type'), 'image/x-icon',
    'TC-FAV-005: ICO accepted as image/x-icon');
RESET ROLE;
SELECT is((SELECT count(*)::int FROM internal.favicon), 1,
    'TC-FAV-005: still a single favicon row');

-- TC-FAV-006: anything else is refused
SELECT throws_ok($$SELECT api.set_favicon(encode('<svg onload="alert(1)"/>'::bytea, 'base64'))$$,
    '22023', 'The favicon must be a PNG or ICO image',
    'TC-FAV-006: SVG (or any non-PNG/ICO) refused');
SELECT throws_ok(
    $$SELECT api.set_favicon(encode('\x89504e470d0a1a0a'::bytea || decode(repeat('00', 65536), 'hex'), 'base64'))$$,
    '22023', 'The favicon must be 64 KiB or smaller',
    'TC-FAV-006: larger than 64 KiB refused');
SELECT throws_ok($$SELECT api.set_favicon('not base64!')$$,
    '22023', 'The favicon must be base64-encoded',
    'TC-FAV-006: invalid base64 refused');

-- TC-FAV-007: the image bytes are kept out of the audit log
SELECT ok(
    NOT (SELECT enabled FROM cyanaudit.tb_audit_field
         WHERE table_schema = 'internal' AND table_name = 'favicon'
           AND column_name = 'content'),
    'TC-FAV-007: internal.favicon.content is not audited');

SELECT * FROM finish();
ROLLBACK;
