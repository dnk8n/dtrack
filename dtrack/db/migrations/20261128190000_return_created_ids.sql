-- migrate:up
-- INSTEAD OF INSERT triggers on the api views now put the new row's id into
-- NEW before returning it, so `Prefer: return=representation` gives the
-- created id instead of null. react-admin 5 rejects a create response with
-- no id ("Invalid dataProvider response for create: missing id"); react-admin
-- 4 silently redirected to /<resource>/null. Bodies are otherwise unchanged
-- from the baseline.

CREATE
OR REPLACE FUNCTION api.time_trackings_instead_of_insert () RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    new_task_id integer;
BEGIN
    INSERT INTO internal.time_trackings (
        description,
        date,
        duration,
        user_id,
        project_id,
        activity_id,
        aow_id
    )
    VALUES (
        NEW.description,
        NEW.date,
        NEW.duration::interval,
        (NEW.user->>'id')::integer,
        (NEW.project->>'id')::integer,
        (NEW.activity->>'id')::integer,
        (NEW.aow->>'id')::integer
    )
    RETURNING task_id INTO new_task_id;
    NEW.id := new_task_id;
    RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.upsert_aoe_teams () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  new_member_ids jsonb;
BEGIN
  -- The trigger function only operates on INSERT or UPDATE operations
  IF (TG_OP = 'INSERT' OR TG_OP = 'UPDATE') THEN
    -- Check if lead.id is empty
    IF NEW.lead->>'id' IS NULL THEN
      RAISE EXCEPTION 'Lead cannot be empty';
    END IF;

    -- Check if the user has permission to edit AoE or Line Manager
    IF (OLD.lead->>'id' <> NEW.lead->>'id' OR OLD.aoe->>'id' <> NEW.aoe->>'id')
    AND NOT pg_has_role('power', 'MEMBER') THEN
      RAISE EXCEPTION 'Permission denied to edit AoE or Line Manager';
    END IF;

    -- If no value is passed in for members, use the lead.id as the default value
    new_member_ids = COALESCE(NULLIF(NEW.member_ids, '[]'), jsonb_build_array(NEW.lead->>'id'));

    -- Delete only the necessary rows for the given aoe_id and lead_id
    DELETE FROM internal.aoe_hierarchies as aoe_hierarchies
    WHERE aoe_id = (OLD.aoe->>'id')::integer
    AND lead_id = (OLD.lead->>'id')::integer
    AND member_id NOT IN (
        SELECT value::integer
        FROM jsonb_array_elements_text(new_member_ids)
    );

    -- Insert only the necessary rows for each member_id in new_member_ids
    INSERT INTO internal.aoe_hierarchies (aoe_id, lead_id, member_id)
    SELECT
        (NEW.aoe->>'id')::integer,
        (NEW.lead->>'id')::integer,
        new_member_id
    FROM (
        SELECT jsonb_array_elements_text(new_member_ids)::integer AS new_member_id
    ) AS new_members
    WHERE new_member_id NOT IN (
        SELECT value::integer
        FROM jsonb_array_elements_text(OLD.member_ids)
    );

    -- Cleanup placeholder if it exists when it shouldn't (i.e. entry where lead_id = member_id is not the only record for given aoe_id)
    DELETE FROM internal.aoe_hierarchies
    WHERE aoe_id = (NEW.aoe->>'id')::integer
      AND lead_id = (NEW.lead->>'id')::integer
      AND lead_id = member_id
      AND EXISTS (
        SELECT 1 FROM internal.aoe_hierarchies
        WHERE aoe_id = (NEW.aoe->>'id')::integer
          AND lead_id = (NEW.lead->>'id')::integer
          AND lead_id <> member_id
      );

    -- Update privileges based on changes using the internal.aoe_teams_grant_or_revoke_privs function
    PERFORM internal.aoe_teams_grant_or_revoke_privs ((NEW.lead->>'id')::integer);

    -- The view's id: zero-padded aoe id followed by zero-padded lead id.
    NEW.id := lpad((NEW.aoe->>'id')::text, 4, '0') || lpad((NEW.lead->>'id')::text, 4, '0');
  END IF;
  RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.upsert_areas_of_expertise () RETURNS TRIGGER AS $$
DECLARE
    new_aoe_id integer;
BEGIN
    IF (TG_OP = 'INSERT') THEN
        INSERT INTO internal.areas_of_expertise (name, description)
        VALUES (NEW.name, NEW.description)
        ON CONFLICT (name) DO UPDATE SET description = EXCLUDED.description
        RETURNING aoe_id INTO new_aoe_id;
        NEW.id := new_aoe_id;
        RETURN NEW;
    ELSIF (TG_OP = 'UPDATE') THEN
        UPDATE internal.areas_of_expertise SET name = NEW.name, description = NEW.description WHERE aoe_id = OLD.id;
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE
OR REPLACE FUNCTION internal.projects_upsert () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    new_project_id integer;
    lead_email_revoke text;
    lead_email_grant text;
BEGIN
    IF NEW.id IS NULL THEN
        INSERT INTO internal.projects (name, description, start_date, end_date)
        VALUES (NEW.name, NEW.description, NEW.start_date, NEW.end_date)
        RETURNING project_id INTO new_project_id;
    ELSE
        new_project_id = NEW.ID;
        INSERT INTO internal.projects (project_id, name, description, start_date, end_date)
        VALUES (new_project_id, NEW.name, NEW.description, NEW.start_date, NEW.end_date)
        ON CONFLICT (project_id)
        DO UPDATE SET
            name = NEW.name,
            description = NEW.description,
            start_date = NEW.start_date,
            end_date = NEW.end_date;
    END IF;

    -- Revoke pm role from removed leads
    FOR lead_email_revoke IN
        SELECT u.email
        FROM internal.user_project_roles upr
        JOIN auth.users u USING (user_id)
        WHERE upr.project_id = new_project_id
        AND upr.is_lead IS TRUE
        AND upr.user_id IN (
            SELECT value::integer FROM jsonb_array_elements_text(OLD.lead_ids)
        )
        AND upr.user_id NOT IN (
            SELECT value::integer FROM jsonb_array_elements_text(NEW.lead_ids)
        )
        AND NOT EXISTS (
            SELECT 1
            FROM internal.user_project_roles upr2
            WHERE upr2.user_id = upr.user_id
            AND upr2.project_id <> new_project_id
            AND upr2.is_lead IS TRUE
        )
    LOOP
        PERFORM auth.revoke_priv(lead_email_revoke, 'pm');
    END LOOP;

    -- Grant pm role to new leads if not already
    FOR lead_email_grant IN
        SELECT email
        FROM jsonb_array_elements_text(NEW.lead_ids) AS lead_id
        JOIN api.employees e ON lead_id::integer = e.id
        WHERE NOT e.roles ? 'pm'
    LOOP
        PERFORM auth.grant_priv(lead_email_grant, 'pm');
    END LOOP;

    -- Delete only the necessary user_project_roles records
    DELETE FROM internal.user_project_roles
    WHERE project_id = new_project_id AND (
        (is_lead = FALSE AND user_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.member_ids)))
        OR (is_lead = TRUE AND user_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.lead_ids)))
    );

    -- Add new members
    INSERT INTO internal.user_project_roles (user_id, project_id, is_lead)
    SELECT member_id::integer, new_project_id, FALSE
    FROM jsonb_array_elements_text(NEW.member_ids) AS member_id
    WHERE member_id::integer NOT IN (SELECT user_id FROM internal.user_project_roles WHERE project_id = new_project_id AND is_lead = FALSE);

    -- Add new leads
    INSERT INTO internal.user_project_roles (user_id, project_id, is_lead)
    SELECT lead_id::integer, new_project_id, TRUE
    FROM jsonb_array_elements_text(NEW.lead_ids) AS lead_id
    WHERE lead_id::integer NOT IN (SELECT user_id FROM internal.user_project_roles WHERE project_id = new_project_id AND is_lead = TRUE);

    -- Delete only the necessary project_areas_of_work records
    DELETE FROM internal.project_areas_of_work
    WHERE project_id = new_project_id AND aow_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.aow_ids));

    -- Add new aows
    INSERT INTO internal.project_areas_of_work (project_id, aow_id)
    SELECT new_project_id, aow_id::integer
    FROM jsonb_array_elements_text(NEW.aow_ids) AS aow_id
    WHERE aow_id::integer NOT IN (SELECT aow_id FROM internal.project_areas_of_work WHERE project_id = new_project_id);

    -- Delete only the necessary project_activities records
    DELETE FROM internal.project_activities
    WHERE project_id = new_project_id AND activity_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.activity_ids));

    -- Add new activities
    INSERT INTO internal.project_activities (project_id, activity_id)
    SELECT new_project_id, activity_id::integer
    FROM jsonb_array_elements_text(NEW.activity_ids) AS activity_id
    WHERE activity_id::integer NOT IN (SELECT activity_id FROM internal.project_activities WHERE project_id = new_project_id);

    NEW.id := new_project_id;
    RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.activities_upsert () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    new_activity_id integer;
BEGIN
    IF NEW.id IS NULL THEN
        INSERT INTO internal.activities (name, description)
        VALUES (NEW.name, NEW.description)
        RETURNING activity_id INTO new_activity_id;
    ELSE
        new_activity_id = NEW.ID;
        INSERT INTO internal.activities (activity_id, name, description)
        VALUES (new_activity_id, NEW.name, NEW.description)
        ON CONFLICT (activity_id)
        DO UPDATE SET
            name = NEW.name,
            description = NEW.description;
    END IF;
    NEW.id := new_activity_id;
    RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.areas_of_work_upsert () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    new_aow_id integer;
BEGIN
    IF NEW.id IS NULL THEN
        INSERT INTO internal.areas_of_work (name)
        VALUES (NEW.name)
        RETURNING aow_id INTO new_aow_id;
    ELSE
        new_aow_id = NEW.ID;
        INSERT INTO internal.areas_of_work (aow_id, name)
        VALUES (new_aow_id, NEW.name)
        ON CONFLICT (aow_id)
        DO UPDATE SET
            name = NEW.name;
    END IF;
    NEW.id := new_aow_id;
    RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.employees_upsert () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    new_user_id integer;
    -- A new employee created without an email gets the creating user's own
    -- domain (the caller's role is their email), so no tenant domain is
    -- configured anywhere: switching Azure tenants needs no code change.
    new_email text = COALESCE(NEW.email, NEW.username || '@' || NULLIF(split_part(current_user, '@', 2), ''));
BEGIN
    IF new_email IS NULL THEN
        RAISE EXCEPTION 'email is required: cannot derive a domain from role %', current_user;
    END IF;
    -- If the new ID is NULL, create a new user using the provided data
    IF NEW.id IS NULL THEN
        EXECUTE 'SELECT auth.create_user($1, $2, $3, $4)'
        INTO new_user_id
        USING new_email, NEW.first_name, NEW.last_name, NEW.position;
    ELSE
        -- Else, update the existing user with the provided data
        new_user_id = NEW.ID;
        INSERT INTO auth.users(user_id, username, email, first_name, last_name, position)
        VALUES (NEW.id, NEW.username, new_email, NEW.first_name, NEW.last_name, NEW.position)
        ON CONFLICT (user_id)
        DO UPDATE SET
            first_name = EXCLUDED.first_name,
            last_name = EXCLUDED.last_name,
            position = EXCLUDED.position;
    END IF;
    -- Delete from user_project_roles where user is no longer a member or a lead
    DELETE FROM internal.user_project_roles
    WHERE user_id = new_user_id AND (
        (is_lead = FALSE AND project_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.member_of_project_ids)))
        OR (is_lead = TRUE AND project_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.lead_of_project_ids)))
    );
    -- Add the user as a member to new projects
    INSERT INTO internal.user_project_roles (user_id, project_id, is_lead)
    SELECT new_user_id, member_project_id::integer, FALSE
    FROM jsonb_array_elements_text(NEW.member_of_project_ids) AS member_project_id
    WHERE member_project_id::integer NOT IN (SELECT project_id FROM internal.user_project_roles WHERE user_id = new_user_id AND is_lead = FALSE);
    -- Add the user as a lead to new projects
    INSERT INTO internal.user_project_roles (user_id, project_id, is_lead)
    SELECT new_user_id, lead_project_id::integer, TRUE
    FROM jsonb_array_elements_text(NEW.lead_of_project_ids) AS lead_project_id
    WHERE lead_project_id::integer NOT IN (SELECT project_id FROM internal.user_project_roles WHERE user_id = new_user_id AND is_lead = TRUE);
    -- If the user was not a lead of any project and now is a lead, grant them 'pm' privilege
    IF jsonb_array_length(COALESCE(OLD.lead_of_project_ids, '[]'::jsonb)) = 0 AND jsonb_array_length(COALESCE(NEW.lead_of_project_ids, '[]'::jsonb)) > 0 THEN
        PERFORM auth.grant_priv(new_email, 'pm');
    -- If the user was a lead of a project and is no longer a lead, revoke their 'pm' privilege
    ELSIF jsonb_array_length(COALESCE(OLD.lead_of_project_ids, '[]'::jsonb)) > 0 AND jsonb_array_length(COALESCE(NEW.lead_of_project_ids, '[]'::jsonb)) = 0 THEN
        PERFORM auth.revoke_priv(new_email, 'pm');
    END IF;
    -- Grant / Revoke Power is necessary
    IF OLD.is_power is FALSE and NEW.is_power is TRUE THEN
        PERFORM auth.grant_power(new_email);
    ELSIF OLD.is_power is TRUE and NEW.is_power is FALSE THEN
        PERFORM auth.revoke_power(new_email);
    END IF;
    -- Return the new row to be inserted/updated
    NEW.id := new_user_id;
    RETURN NEW;
END;
$$;

-- migrate:down
-- The baseline definitions.

CREATE
OR REPLACE FUNCTION api.time_trackings_instead_of_insert () RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO internal.time_trackings (
        description,
        date,
        duration,
        user_id,
        project_id,
        activity_id,
        aow_id
    )
    VALUES (
        NEW.description,
        NEW.date,
        NEW.duration::interval,
        (NEW.user->>'id')::integer,
        (NEW.project->>'id')::integer,
        (NEW.activity->>'id')::integer,
        (NEW.aow->>'id')::integer
    );
    RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.upsert_aoe_teams () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  new_member_ids jsonb;
BEGIN
  -- The trigger function only operates on INSERT or UPDATE operations
  IF (TG_OP = 'INSERT' OR TG_OP = 'UPDATE') THEN
    -- Check if lead.id is empty
    IF NEW.lead->>'id' IS NULL THEN
      RAISE EXCEPTION 'Lead cannot be empty';
    END IF;

    -- Check if the user has permission to edit AoE or Line Manager
    IF (OLD.lead->>'id' <> NEW.lead->>'id' OR OLD.aoe->>'id' <> NEW.aoe->>'id')
    AND NOT pg_has_role('power', 'MEMBER') THEN
      RAISE EXCEPTION 'Permission denied to edit AoE or Line Manager';
    END IF;

    -- If no value is passed in for members, use the lead.id as the default value
    new_member_ids = COALESCE(NULLIF(NEW.member_ids, '[]'), jsonb_build_array(NEW.lead->>'id'));

    -- Delete only the necessary rows for the given aoe_id and lead_id
    DELETE FROM internal.aoe_hierarchies as aoe_hierarchies
    WHERE aoe_id = (OLD.aoe->>'id')::integer
    AND lead_id = (OLD.lead->>'id')::integer
    AND member_id NOT IN (
        SELECT value::integer
        FROM jsonb_array_elements_text(new_member_ids)
    );

    -- Insert only the necessary rows for each member_id in new_member_ids
    INSERT INTO internal.aoe_hierarchies (aoe_id, lead_id, member_id)
    SELECT
        (NEW.aoe->>'id')::integer,
        (NEW.lead->>'id')::integer,
        new_member_id
    FROM (
        SELECT jsonb_array_elements_text(new_member_ids)::integer AS new_member_id
    ) AS new_members
    WHERE new_member_id NOT IN (
        SELECT value::integer
        FROM jsonb_array_elements_text(OLD.member_ids)
    );

    -- Cleanup placeholder if it exists when it shouldn't (i.e. entry where lead_id = member_id is not the only record for given aoe_id)
    DELETE FROM internal.aoe_hierarchies
    WHERE aoe_id = (NEW.aoe->>'id')::integer
      AND lead_id = (NEW.lead->>'id')::integer
      AND lead_id = member_id
      AND EXISTS (
        SELECT 1 FROM internal.aoe_hierarchies
        WHERE aoe_id = (NEW.aoe->>'id')::integer
          AND lead_id = (NEW.lead->>'id')::integer
          AND lead_id <> member_id
      );

    -- Update privileges based on changes using the internal.aoe_teams_grant_or_revoke_privs function
    PERFORM internal.aoe_teams_grant_or_revoke_privs ((NEW.lead->>'id')::integer);

  END IF;
  RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.upsert_areas_of_expertise () RETURNS TRIGGER AS $$
BEGIN
    IF (TG_OP = 'INSERT') THEN
        INSERT INTO internal.areas_of_expertise (name, description)
        VALUES (NEW.name, NEW.description)
        ON CONFLICT (name) DO UPDATE SET description = EXCLUDED.description;
        RETURN NEW;
    ELSIF (TG_OP = 'UPDATE') THEN
        UPDATE internal.areas_of_expertise SET name = NEW.name, description = NEW.description WHERE aoe_id = OLD.id;
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE
OR REPLACE FUNCTION internal.projects_upsert () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    new_project_id integer;
    lead_email_revoke text;
    lead_email_grant text;
BEGIN
    IF NEW.id IS NULL THEN
        INSERT INTO internal.projects (name, description, start_date, end_date)
        VALUES (NEW.name, NEW.description, NEW.start_date, NEW.end_date)
        RETURNING project_id INTO new_project_id;
    ELSE
        new_project_id = NEW.ID;
        INSERT INTO internal.projects (project_id, name, description, start_date, end_date)
        VALUES (new_project_id, NEW.name, NEW.description, NEW.start_date, NEW.end_date)
        ON CONFLICT (project_id)
        DO UPDATE SET
            name = NEW.name,
            description = NEW.description,
            start_date = NEW.start_date,
            end_date = NEW.end_date;
    END IF;

    -- Revoke pm role from removed leads
    FOR lead_email_revoke IN
        SELECT u.email
        FROM internal.user_project_roles upr
        JOIN auth.users u USING (user_id)
        WHERE upr.project_id = new_project_id
        AND upr.is_lead IS TRUE
        AND upr.user_id IN (
            SELECT value::integer FROM jsonb_array_elements_text(OLD.lead_ids)
        )
        AND upr.user_id NOT IN (
            SELECT value::integer FROM jsonb_array_elements_text(NEW.lead_ids)
        )
        AND NOT EXISTS (
            SELECT 1
            FROM internal.user_project_roles upr2
            WHERE upr2.user_id = upr.user_id
            AND upr2.project_id <> new_project_id
            AND upr2.is_lead IS TRUE
        )
    LOOP
        PERFORM auth.revoke_priv(lead_email_revoke, 'pm');
    END LOOP;

    -- Grant pm role to new leads if not already
    FOR lead_email_grant IN
        SELECT email
        FROM jsonb_array_elements_text(NEW.lead_ids) AS lead_id
        JOIN api.employees e ON lead_id::integer = e.id
        WHERE NOT e.roles ? 'pm'
    LOOP
        PERFORM auth.grant_priv(lead_email_grant, 'pm');
    END LOOP;

    -- Delete only the necessary user_project_roles records
    DELETE FROM internal.user_project_roles
    WHERE project_id = new_project_id AND (
        (is_lead = FALSE AND user_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.member_ids)))
        OR (is_lead = TRUE AND user_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.lead_ids)))
    );

    -- Add new members
    INSERT INTO internal.user_project_roles (user_id, project_id, is_lead)
    SELECT member_id::integer, new_project_id, FALSE
    FROM jsonb_array_elements_text(NEW.member_ids) AS member_id
    WHERE member_id::integer NOT IN (SELECT user_id FROM internal.user_project_roles WHERE project_id = new_project_id AND is_lead = FALSE);

    -- Add new leads
    INSERT INTO internal.user_project_roles (user_id, project_id, is_lead)
    SELECT lead_id::integer, new_project_id, TRUE
    FROM jsonb_array_elements_text(NEW.lead_ids) AS lead_id
    WHERE lead_id::integer NOT IN (SELECT user_id FROM internal.user_project_roles WHERE project_id = new_project_id AND is_lead = TRUE);

    -- Delete only the necessary project_areas_of_work records
    DELETE FROM internal.project_areas_of_work
    WHERE project_id = new_project_id AND aow_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.aow_ids));

    -- Add new aows
    INSERT INTO internal.project_areas_of_work (project_id, aow_id)
    SELECT new_project_id, aow_id::integer
    FROM jsonb_array_elements_text(NEW.aow_ids) AS aow_id
    WHERE aow_id::integer NOT IN (SELECT aow_id FROM internal.project_areas_of_work WHERE project_id = new_project_id);

    -- Delete only the necessary project_activities records
    DELETE FROM internal.project_activities
    WHERE project_id = new_project_id AND activity_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.activity_ids));

    -- Add new activities
    INSERT INTO internal.project_activities (project_id, activity_id)
    SELECT new_project_id, activity_id::integer
    FROM jsonb_array_elements_text(NEW.activity_ids) AS activity_id
    WHERE activity_id::integer NOT IN (SELECT activity_id FROM internal.project_activities WHERE project_id = new_project_id);

    RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.activities_upsert () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    new_activity_id integer;
BEGIN
    IF NEW.id IS NULL THEN
        INSERT INTO internal.activities (name, description)
        VALUES (NEW.name, NEW.description)
        RETURNING activity_id INTO new_activity_id;
    ELSE
        new_activity_id = NEW.ID;
        INSERT INTO internal.activities (activity_id, name, description)
        VALUES (new_activity_id, NEW.name, NEW.description)
        ON CONFLICT (activity_id)
        DO UPDATE SET
            name = NEW.name,
            description = NEW.description;
    END IF;
    RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.areas_of_work_upsert () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    new_aow_id integer;
BEGIN
    IF NEW.id IS NULL THEN
        INSERT INTO internal.areas_of_work (name)
        VALUES (NEW.name)
        RETURNING aow_id INTO new_aow_id;
    ELSE
        new_aow_id = NEW.ID;
        INSERT INTO internal.areas_of_work (aow_id, name)
        VALUES (new_aow_id, NEW.name)
        ON CONFLICT (aow_id)
        DO UPDATE SET
            name = NEW.name;
    END IF;
    RETURN NEW;
END;
$$;

CREATE
OR REPLACE FUNCTION internal.employees_upsert () RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    new_user_id integer;
    -- A new employee created without an email gets the creating user's own
    -- domain (the caller's role is their email), so no tenant domain is
    -- configured anywhere: switching Azure tenants needs no code change.
    new_email text = COALESCE(NEW.email, NEW.username || '@' || NULLIF(split_part(current_user, '@', 2), ''));
BEGIN
    IF new_email IS NULL THEN
        RAISE EXCEPTION 'email is required: cannot derive a domain from role %', current_user;
    END IF;
    -- If the new ID is NULL, create a new user using the provided data
    IF NEW.id IS NULL THEN
        EXECUTE 'SELECT auth.create_user($1, $2, $3, $4)'
        INTO new_user_id
        USING new_email, NEW.first_name, NEW.last_name, NEW.position;
    ELSE
        -- Else, update the existing user with the provided data
        new_user_id = NEW.ID;
        INSERT INTO auth.users(user_id, username, email, first_name, last_name, position)
        VALUES (NEW.id, NEW.username, new_email, NEW.first_name, NEW.last_name, NEW.position)
        ON CONFLICT (user_id)
        DO UPDATE SET
            first_name = EXCLUDED.first_name,
            last_name = EXCLUDED.last_name,
            position = EXCLUDED.position;
    END IF;
    -- Delete from user_project_roles where user is no longer a member or a lead
    DELETE FROM internal.user_project_roles
    WHERE user_id = new_user_id AND (
        (is_lead = FALSE AND project_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.member_of_project_ids)))
        OR (is_lead = TRUE AND project_id NOT IN (SELECT value::integer FROM jsonb_array_elements_text(NEW.lead_of_project_ids)))
    );
    -- Add the user as a member to new projects
    INSERT INTO internal.user_project_roles (user_id, project_id, is_lead)
    SELECT new_user_id, member_project_id::integer, FALSE
    FROM jsonb_array_elements_text(NEW.member_of_project_ids) AS member_project_id
    WHERE member_project_id::integer NOT IN (SELECT project_id FROM internal.user_project_roles WHERE user_id = new_user_id AND is_lead = FALSE);
    -- Add the user as a lead to new projects
    INSERT INTO internal.user_project_roles (user_id, project_id, is_lead)
    SELECT new_user_id, lead_project_id::integer, TRUE
    FROM jsonb_array_elements_text(NEW.lead_of_project_ids) AS lead_project_id
    WHERE lead_project_id::integer NOT IN (SELECT project_id FROM internal.user_project_roles WHERE user_id = new_user_id AND is_lead = TRUE);
    -- If the user was not a lead of any project and now is a lead, grant them 'pm' privilege
    IF jsonb_array_length(COALESCE(OLD.lead_of_project_ids, '[]'::jsonb)) = 0 AND jsonb_array_length(COALESCE(NEW.lead_of_project_ids, '[]'::jsonb)) > 0 THEN
        PERFORM auth.grant_priv(new_email, 'pm');
    -- If the user was a lead of a project and is no longer a lead, revoke their 'pm' privilege
    ELSIF jsonb_array_length(COALESCE(OLD.lead_of_project_ids, '[]'::jsonb)) > 0 AND jsonb_array_length(COALESCE(NEW.lead_of_project_ids, '[]'::jsonb)) = 0 THEN
        PERFORM auth.revoke_priv(new_email, 'pm');
    END IF;
    -- Grant / Revoke Power is necessary
    IF OLD.is_power is FALSE and NEW.is_power is TRUE THEN
        PERFORM auth.grant_power(new_email);
    ELSIF OLD.is_power is TRUE and NEW.is_power is FALSE THEN
        PERFORM auth.revoke_power(new_email);
    END IF;
    -- Return the new row to be inserted/updated
    RETURN NEW;
END;
$$;
