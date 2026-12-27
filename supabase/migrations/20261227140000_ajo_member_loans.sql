-- Member loan settings and applications. Interest is simple monthly interest:
-- principal × monthly rate × number of months.

CREATE TABLE IF NOT EXISTS loan_settings (
  id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  monthly_interest_rate numeric NOT NULL DEFAULT 10 CHECK (monthly_interest_rate >= 0 AND monthly_interest_rate <= 100),
  allowed_terms_months integer[] NOT NULL DEFAULT ARRAY[1, 3, 6, 12],
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (cardinality(allowed_terms_months) > 0),
  CHECK (0 < ALL(allowed_terms_months)),
  CHECK (cardinality(allowed_terms_months) <= 24),
  CHECK (array_position(allowed_terms_months, NULL) IS NULL)
);

INSERT INTO loan_settings (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS loan_applications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  member_id uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  principal numeric NOT NULL CHECK (principal > 0),
  monthly_interest_rate numeric NOT NULL CHECK (monthly_interest_rate >= 0),
  term_months integer NOT NULL CHECK (term_months > 0),
  interest_amount numeric NOT NULL CHECK (interest_amount >= 0),
  total_repayment numeric NOT NULL CHECK (total_repayment >= principal),
  monthly_installment numeric NOT NULL CHECK (monthly_installment > 0),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'declined', 'disbursed')),
  member_note text NOT NULL DEFAULT '',
  admin_note text NOT NULL DEFAULT '',
  reviewed_by uuid REFERENCES profiles(id),
  reviewed_at timestamptz,
  disbursed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS loan_applications_member_created_idx
  ON loan_applications(member_id, created_at DESC);
CREATE INDEX IF NOT EXISTS loan_applications_status_created_idx
  ON loan_applications(status, created_at DESC);

ALTER TABLE loan_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE loan_applications ENABLE ROW LEVEL SECURITY;

GRANT SELECT, UPDATE ON loan_settings TO authenticated;
GRANT SELECT ON loan_applications TO authenticated;

DROP POLICY IF EXISTS "loan_settings_select_active_members" ON loan_settings;
CREATE POLICY "loan_settings_select_active_members" ON loan_settings
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.status = 'active'
  )
);

DROP POLICY IF EXISTS "loan_settings_update_admin" ON loan_settings;
CREATE POLICY "loan_settings_update_admin" ON loan_settings
FOR UPDATE TO authenticated
USING (is_active_admin())
WITH CHECK (is_active_admin());

DROP POLICY IF EXISTS "loan_applications_select_scoped" ON loan_applications;
CREATE POLICY "loan_applications_select_scoped" ON loan_applications
FOR SELECT TO authenticated
USING (auth.uid() = member_id OR is_active_admin());

CREATE OR REPLACE FUNCTION apply_for_loan(
  p_principal numeric,
  p_term_months integer,
  p_member_note text DEFAULT ''
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  member_row profiles%ROWTYPE;
  settings_row loan_settings%ROWTYPE;
  interest numeric;
  total numeric;
  installment numeric;
  application_row loan_applications%ROWTYPE;
BEGIN
  SELECT * INTO member_row FROM profiles WHERE id = auth.uid();
  IF NOT FOUND OR member_row.role <> 'member' OR member_row.status <> 'active' THEN
    RAISE EXCEPTION 'Only active members can apply for a loan';
  END IF;
  IF p_principal IS NULL OR p_principal <= 0 OR p_principal::text IN ('NaN', 'Infinity', '-Infinity') THEN
    RAISE EXCEPTION 'Loan amount must be greater than zero';
  END IF;

  SELECT * INTO settings_row FROM loan_settings WHERE id = 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Loan settings have not been configured';
  END IF;
  IF p_term_months IS NULL OR NOT (settings_row.allowed_terms_months @> ARRAY[p_term_months]) THEN
    RAISE EXCEPTION 'Choose one of the repayment terms configured by the administrator';
  END IF;

  interest := round(p_principal * settings_row.monthly_interest_rate / 100 * p_term_months, 2);
  total := p_principal + interest;
  installment := round(total / p_term_months, 2);

  INSERT INTO loan_applications (
    member_id, principal, monthly_interest_rate, term_months,
    interest_amount, total_repayment, monthly_installment, member_note
  ) VALUES (
    member_row.id, p_principal, settings_row.monthly_interest_rate, p_term_months,
    interest, total, installment, left(trim(COALESCE(p_member_note, '')), 1000)
  )
  RETURNING * INTO application_row;

  RETURN json_build_object(
    'ok', true,
    'application', row_to_json(application_row)
  );
END;
$$;

CREATE OR REPLACE FUNCTION review_loan_application(
  p_application_id uuid,
  p_decision text,
  p_admin_note text DEFAULT ''
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  application_row loan_applications%ROWTYPE;
BEGIN
  IF NOT is_active_admin() THEN
    RAISE EXCEPTION 'Only an active administrator can review loan applications';
  END IF;
  IF p_decision IS NULL OR p_decision NOT IN ('approved', 'declined') THEN
    RAISE EXCEPTION 'Decision must be approved or declined';
  END IF;

  SELECT * INTO application_row FROM loan_applications
  WHERE id = p_application_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Loan application not found';
  END IF;
  IF application_row.status <> 'pending' THEN
    RAISE EXCEPTION 'This loan application has already been reviewed';
  END IF;

  UPDATE loan_applications
  SET status = p_decision,
      admin_note = left(trim(COALESCE(p_admin_note, '')), 1000),
      reviewed_by = auth.uid(), reviewed_at = now()
  WHERE id = p_application_id;

  RETURN json_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION mark_loan_disbursed(p_application_id uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  application_status text;
BEGIN
  IF NOT is_active_admin() THEN
    RAISE EXCEPTION 'Only an active administrator can record a loan payout';
  END IF;

  SELECT status INTO application_status FROM loan_applications
  WHERE id = p_application_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Loan application not found';
  END IF;
  IF application_status <> 'approved' THEN
    RAISE EXCEPTION 'Only an approved loan can be marked as paid out';
  END IF;

  UPDATE loan_applications
  SET status = 'disbursed', disbursed_at = now()
  WHERE id = p_application_id;

  RETURN json_build_object('ok', true);
END;
$$;

REVOKE EXECUTE ON FUNCTION apply_for_loan(numeric, integer, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION apply_for_loan(numeric, integer, text) TO authenticated;
REVOKE EXECUTE ON FUNCTION review_loan_application(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION review_loan_application(uuid, text, text) TO authenticated;
REVOKE EXECUTE ON FUNCTION mark_loan_disbursed(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION mark_loan_disbursed(uuid) TO authenticated;
