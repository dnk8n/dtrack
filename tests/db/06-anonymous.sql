-- The anonymous role's whole privilege surface. PostgREST runs every request
-- without a valid token as `anon` against the `api` schema (and calls
-- pre.request first), and the site is public, so anything granted here is
-- granted to the internet. Only onboarding may be reachable: a new user posts
-- their Microsoft ID token to api.onboard, which validates it itself
-- (SECURITY DEFINER). Test case ids: docs/development/test-cases.md
BEGIN;

SELECT plan(7);

-- TC-SCH-009: anon holds no privilege of any kind on api or pre relations
-- (tables, views, materialized views), down to single columns.
SELECT is_empty($$
    SELECT format('%I.%I %s', n.nspname, c.relname, p.priv)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    CROSS JOIN unnest(ARRAY['SELECT', 'INSERT', 'UPDATE', 'REFERENCES']) AS p(priv)
    WHERE n.nspname IN ('api', 'pre')
      AND c.relkind IN ('r', 'v', 'm', 'f', 'p')
      AND has_any_column_privilege('anon', c.oid, p.priv)
    UNION ALL
    SELECT format('%I.%I %s', n.nspname, c.relname, p.priv)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    CROSS JOIN unnest(ARRAY['DELETE', 'TRUNCATE', 'TRIGGER']) AS p(priv)
    WHERE n.nspname IN ('api', 'pre')
      AND c.relkind IN ('r', 'v', 'm', 'f', 'p')
      AND has_table_privilege('anon', c.oid, p.priv)
    UNION ALL
    SELECT format('%I.%I %s', n.nspname, c.relname, p.priv)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    CROSS JOIN unnest(ARRAY['USAGE', 'SELECT', 'UPDATE']) AS p(priv)
    WHERE n.nspname IN ('api', 'pre')
      AND c.relkind = 'S'
      AND has_sequence_privilege('anon', c.oid, p.priv)
$$, 'TC-SCH-009: anon has no privilege on any api or pre table, view, column or sequence');

-- TC-SCH-009: the only functions anon may execute there are onboarding,
-- the pre-request hook, and reading the favicon (browsers fetch it without
-- credentials; TC-FAV-002).
SELECT set_eq($$
    SELECT format('%I.%I', n.nspname, p.proname)
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname IN ('api', 'pre')
      AND has_function_privilege('anon', p.oid, 'EXECUTE')
$$, ARRAY['api.favicon', 'api.onboard', 'pre.request'],
'TC-SCH-009: anon may execute only api.favicon, api.onboard and pre.request');

-- TC-SCH-009: anon can't reach the data schemas, nor borrow another role's
-- privileges.
SELECT ok(
    NOT has_schema_privilege('anon', 'internal', 'USAGE'),
    'TC-SCH-009: anon has no usage on schema internal');
SELECT ok(
    NOT has_schema_privilege('anon', 'auth', 'USAGE'),
    'TC-SCH-009: anon has no usage on schema auth');
SELECT is_empty($$
    SELECT r.rolname
    FROM pg_auth_members m
    JOIN pg_roles r ON r.oid = m.roleid
    WHERE m.member = 'anon'::regrole
$$, 'TC-SCH-009: anon is a member of no other role');

-- TC-SCH-010: pre.request() skips the user lookup for anon (it can't use
-- schema auth, which used to log a permission WARNING on every anonymous
-- request, e.g. each /favicon.png fetch), and still sets cyanaudit.uid for
-- a signed-in user. The no-WARNING half is checked end to end by TC-E2E-061.
SELECT set_config('cyanaudit.uid', '', true);
SET ROLE anon;
SELECT pre.request();
RESET ROLE;
SELECT is(current_setting('cyanaudit.uid', true), '',
    'TC-SCH-010: pre.request as anon leaves cyanaudit.uid unset');

SELECT auth.create_user('pre.request@example.com');
SET ROLE "pre.request@example.com";
SELECT pre.request();
RESET ROLE;
SELECT is(current_setting('cyanaudit.uid', true),
    (SELECT user_id::text FROM auth.users WHERE email = 'pre.request@example.com'),
    'TC-SCH-010: pre.request as a user sets cyanaudit.uid to their user id');

SELECT * FROM finish();
ROLLBACK;
