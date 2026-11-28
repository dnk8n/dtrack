-- migrate:up
-- PostgREST runs pre.request() before every request, including anonymous
-- ones as `anon`: browsers fetch /favicon.png without credentials (so every
-- page load, and the Settings page's preview), and so does onboarding. anon
-- has no user id and, by design, no usage on schema auth (TC-SCH-009), so
-- looking it up failed and the handler logged a WARNING each time:
-- "permission denied for schema auth", or "for function
-- get_current_user_id" on a connection whose cached plan had already
-- resolved the function for a signed-in user. Skip the lookup for roles
-- without basic's privileges; real permission problems still warn.
CREATE OR REPLACE FUNCTION pre.request () RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    v_state TEXT;
    v_msg TEXT;
BEGIN
    IF NOT pg_has_role('basic', 'USAGE') THEN
        RETURN;
    END IF;
    -- TODO: Consider checking audience and issuer
    PERFORM set_config('cyanaudit.uid', auth.get_current_user_id()::varchar, true);
EXCEPTION
    WHEN insufficient_privilege THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        RAISE WARNING '%: %', v_state, v_msg;
END;
$$;

-- migrate:down
CREATE OR REPLACE FUNCTION pre.request () RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    v_state TEXT;
    v_msg TEXT;
BEGIN
    -- TODO: Consider checking audience and issuer
    PERFORM set_config('cyanaudit.uid', auth.get_current_user_id()::varchar, true);
EXCEPTION
    WHEN insufficient_privilege THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        RAISE WARNING '%: %', v_state, v_msg;
END;
$$;
