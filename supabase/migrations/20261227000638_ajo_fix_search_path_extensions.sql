/*
# Recreate account functions with extensions schema on search path

1. Changed Functions
- `setup_first_admin(full_name, phone, email, password)` and
  `create_member_account(...)` now set `search_path = public, extensions`
  so crypt()/gen_salt() (pgcrypto) resolve. Logic unchanged otherwise.

2. Security
- Same grants as before: setup_first_admin callable by anon+authenticated
  (it self-refuses once an admin exists); create_member_account admins only.
*/

CREATE OR REPLACE FUNCTION setup_first_admin(
  p_full_name text,
  p_phone text,
  p_email text,
  p_password text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  admin_count integer;
  new_id uuid;
  v_email text;
BEGIN
  SELECT count(*) INTO admin_count FROM profiles WHERE role = 'admin';
  IF admin_count > 0 THEN
    RETURN json_build_object('ok', false, 'error', 'An administrator already exists');
  END IF;

  IF p_password IS NULL OR length(p_password) < 8 THEN
    RETURN json_build_object('ok', false, 'error', 'Password must be at least 8 characters');
  END IF;

  IF p_full_name IS NULL OR length(trim(p_full_name)) < 2 THEN
    RETURN json_build_object('ok', false, 'error', 'Full name is required');
  END IF;

  v_email := lower(trim(COALESCE(p_email, '')));
  IF v_email = '' THEN
    RETURN json_build_object('ok', false, 'error', 'Email is required for the administrator');
  END IF;

  SELECT id INTO new_id FROM auth.users WHERE email = v_email;
  IF new_id IS NOT NULL THEN
    RETURN json_build_object('ok', false, 'error', 'An account with this email already exists');
  END IF;

  INSERT INTO auth.users (
    instance_id, id, aud, role, email, encrypted_password,
    email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
    confirmation_token, recovery_token, email_change, email_change_token_new,
    phone, phone_confirmed_at
  ) VALUES (
    '00000000-0000-0000-0000-000000000000', gen_random_uuid(), 'authenticated', 'authenticated',
    v_email, crypt(p_password, gen_salt('bf')),
    now(), '{"role":"admin"}'::jsonb, '{}'::jsonb,
    '', '', '', '',
    NULLIF(trim(p_phone), ''), CASE WHEN NULLIF(trim(p_phone), '') IS NOT NULL THEN now() END
  ) RETURNING id INTO new_id;

  INSERT INTO profiles (id, full_name, phone, email, role)
  VALUES (new_id, trim(p_full_name), NULLIF(trim(p_phone), ''), v_email, 'admin');

  RETURN json_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION create_member_account(
  p_full_name text,
  p_phone text,
  p_email text,
  p_contribution_amount numeric,
  p_opening_balance numeric DEFAULT 0,
  p_status text DEFAULT 'active',
  p_password text DEFAULT NULL
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  new_id uuid;
  tmp_password text;
  v_email text;
  existing_profile boolean;
BEGIN
  IF NOT is_active_admin() THEN
    RAISE EXCEPTION 'Only an active administrator can add members';
  END IF;

  IF p_full_name IS NULL OR length(trim(p_full_name)) < 2 THEN
    RAISE EXCEPTION 'Full name is required';
  END IF;

  IF p_phone IS NULL OR length(trim(p_phone)) < 7 THEN
    RAISE EXCEPTION 'A phone number is required';
  END IF;

  IF p_contribution_amount IS NULL OR p_contribution_amount <= 0 THEN
    RAISE EXCEPTION 'Contribution amount must be greater than zero';
  END IF;

  IF COALESCE(p_opening_balance, 0) < 0 THEN
    RAISE EXCEPTION 'Opening balance cannot be negative';
  END IF;

  IF p_status NOT IN ('active', 'inactive') THEN
    RAISE EXCEPTION 'Status must be active or inactive';
  END IF;

  v_email := lower(trim(COALESCE(p_email, '')));
  IF v_email = '' THEN
    v_email := regexp_replace(trim(p_phone), '[^0-9a-zA-Z]', '', 'g') || '@ajo.member';
  END IF;

  new_id := NULL;
  SELECT id INTO new_id FROM auth.users WHERE phone = trim(p_phone);
  IF new_id IS NULL THEN
    SELECT id INTO new_id FROM auth.users WHERE email = v_email;
  END IF;

  IF new_id IS NULL THEN
    tmp_password := COALESCE(NULLIF(p_password, ''), 'ajo-' || substr(md5(random()::text || clock_timestamp()::text), 1, 8));
    INSERT INTO auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
      confirmation_token, recovery_token, email_change, email_change_token_new,
      phone, phone_confirmed_at
    ) VALUES (
      '00000000-0000-0000-0000-000000000000', gen_random_uuid(), 'authenticated', 'authenticated',
      v_email, crypt(tmp_password, gen_salt('bf')),
      now(), '{"role":"member"}'::jsonb, '{}'::jsonb,
      '', '', '', '',
      trim(p_phone), now()
    ) RETURNING id INTO new_id;
  ELSE
    IF p_password IS NOT NULL AND length(p_password) >= 8 THEN
      UPDATE auth.users
      SET encrypted_password = crypt(p_password, gen_salt('bf'))
      WHERE id = new_id;
      tmp_password := p_password;
    ELSE
      tmp_password := NULL;
    END IF;
  END IF;

  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = new_id) INTO existing_profile;

  INSERT INTO profiles (id, full_name, phone, email, role, contribution_amount, opening_balance, status)
  VALUES (new_id, trim(p_full_name), trim(p_phone), v_email, 'member',
          p_contribution_amount, COALESCE(p_opening_balance, 0), p_status)
  ON CONFLICT (id) DO UPDATE
  SET full_name = EXCLUDED.full_name,
      phone = EXCLUDED.phone,
      email = EXCLUDED.email,
      contribution_amount = EXCLUDED.contribution_amount,
      status = EXCLUDED.status;

  IF COALESCE(p_opening_balance, 0) > 0 AND NOT EXISTS (
    SELECT 1 FROM contributions
    WHERE member_id = new_id AND type = 'opening'
  ) THEN
    INSERT INTO contributions (member_id, amount, type, note, created_by)
    VALUES (new_id, p_opening_balance, 'opening', 'Opening balance from previous records', auth.uid());
  END IF;

  RETURN json_build_object(
    'ok', true,
    'email', v_email,
    'password', tmp_password,
    'existing', existing_profile
  );
END;
$$;

REVOKE EXECUTE ON FUNCTION setup_first_admin(text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION setup_first_admin(text, text, text, text) TO anon, authenticated;
REVOKE EXECUTE ON FUNCTION create_member_account(text, text, text, numeric, numeric, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION create_member_account(text, text, text, numeric, numeric, text, text) TO authenticated;