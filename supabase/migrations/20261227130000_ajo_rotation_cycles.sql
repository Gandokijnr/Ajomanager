-- Rotating Ajo cycles: a configurable pot, an admin-ordered payout queue,
-- contributions attached to the active turn, and auditable payout completion.

CREATE TABLE IF NOT EXISTS ajo_cycles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  payout_amount numeric NOT NULL CHECK (payout_amount > 0),
  frequency text NOT NULL CHECK (frequency IN ('monthly', 'yearly')),
  starts_on date NOT NULL,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'completed')),
  created_by uuid NOT NULL REFERENCES profiles(id),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS ajo_cycles_one_active
  ON ajo_cycles ((status)) WHERE status = 'active';

CREATE TABLE IF NOT EXISTS ajo_turns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  cycle_id uuid NOT NULL REFERENCES ajo_cycles(id) ON DELETE CASCADE,
  member_id uuid NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
  member_name text NOT NULL,
  position integer NOT NULL CHECK (position > 0),
  payout_date date NOT NULL,
  status text NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'paid')),
  paid_at timestamptz,
  paid_by uuid REFERENCES profiles(id),
  admin_note text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (cycle_id, member_id),
  UNIQUE (cycle_id, position)
);

CREATE INDEX IF NOT EXISTS ajo_turns_cycle_order ON ajo_turns(cycle_id, position);

ALTER TABLE contributions ADD COLUMN IF NOT EXISTS turn_id uuid REFERENCES ajo_turns(id) ON DELETE SET NULL;
ALTER TABLE payment_notifications ADD COLUMN IF NOT EXISTS turn_id uuid REFERENCES ajo_turns(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS contributions_turn_id_idx ON contributions(turn_id);
CREATE INDEX IF NOT EXISTS notifications_turn_id_idx ON payment_notifications(turn_id);

ALTER TABLE ajo_cycles ENABLE ROW LEVEL SECURITY;
ALTER TABLE ajo_turns ENABLE ROW LEVEL SECURITY;

GRANT SELECT ON ajo_cycles, ajo_turns TO authenticated;
GRANT INSERT ON contributions TO authenticated;

DROP POLICY IF EXISTS "ajo_cycles_select_active_members" ON ajo_cycles;
CREATE POLICY "ajo_cycles_select_active_members" ON ajo_cycles
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.status = 'active'
  )
);

DROP POLICY IF EXISTS "ajo_turns_select_active_members" ON ajo_turns;
CREATE POLICY "ajo_turns_select_active_members" ON ajo_turns
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.status = 'active'
  )
);

DROP POLICY IF EXISTS "notifications_insert_own" ON payment_notifications;
CREATE POLICY "notifications_insert_own" ON payment_notifications
FOR INSERT TO authenticated
WITH CHECK (
  auth.uid() = member_id
  AND EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.status = 'active'
  )
  AND EXISTS (
    SELECT 1
    FROM ajo_cycles c
    JOIN ajo_turns t ON t.cycle_id = c.id
    WHERE c.status = 'active'
      AND t.status = 'queued'
      AND t.id = payment_notifications.turn_id
      AND t.id = (
        SELECT t2.id
        FROM ajo_turns t2
        WHERE t2.cycle_id = c.id AND t2.status = 'queued'
        ORDER BY t2.position
        LIMIT 1
      )
  )
);

CREATE OR REPLACE FUNCTION start_ajo_cycle(
  p_payout_amount numeric,
  p_frequency text,
  p_starts_on date,
  p_member_ids uuid[]
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  cycle_id uuid;
  expected_count integer;
  supplied_count integer;
  member_id uuid;
  turn_position integer := 0;
  payout_date date;
BEGIN
  IF NOT is_active_admin() THEN
    RAISE EXCEPTION 'Only an active administrator can start an Ajo cycle';
  END IF;
  IF p_payout_amount IS NULL OR p_payout_amount <= 0 THEN
    RAISE EXCEPTION 'Payout amount must be greater than zero';
  END IF;
  IF p_frequency IS NULL OR p_frequency NOT IN ('monthly', 'yearly') THEN
    RAISE EXCEPTION 'Frequency must be monthly or yearly';
  END IF;
  IF p_starts_on IS NULL THEN
    RAISE EXCEPTION 'A cycle start date is required';
  END IF;
  IF EXISTS (SELECT 1 FROM ajo_cycles WHERE status = 'active') THEN
    RAISE EXCEPTION 'Complete the active cycle before starting another';
  END IF;

  SELECT count(*) INTO expected_count
  FROM profiles WHERE role = 'member' AND status = 'active';
  SELECT count(DISTINCT selected.member_id) INTO supplied_count
  FROM unnest(COALESCE(p_member_ids, ARRAY[]::uuid[])) AS selected(member_id);

  IF expected_count = 0 OR supplied_count <> expected_count
      OR COALESCE(array_length(p_member_ids, 1), 0) <> supplied_count THEN
    RAISE EXCEPTION 'Include every active member once in the payout order';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM unnest(p_member_ids) AS selected(member_id)
    LEFT JOIN profiles p ON p.id = selected.member_id
    WHERE p.id IS NULL OR p.role <> 'member' OR p.status <> 'active'
  ) THEN
    RAISE EXCEPTION 'Payout order contains an unavailable member';
  END IF;

  INSERT INTO ajo_cycles (payout_amount, frequency, starts_on, created_by)
  VALUES (p_payout_amount, p_frequency, p_starts_on, auth.uid())
  RETURNING id INTO cycle_id;

  FOREACH member_id IN ARRAY p_member_ids LOOP
    turn_position := turn_position + 1;
    payout_date := (p_starts_on + CASE
      WHEN p_frequency = 'monthly' THEN (turn_position - 1) * INTERVAL '1 month'
      ELSE (turn_position - 1) * INTERVAL '1 year'
    END)::date;

    INSERT INTO ajo_turns (cycle_id, member_id, member_name, position, payout_date)
    SELECT cycle_id, p.id, p.full_name, turn_position, payout_date
    FROM profiles p WHERE p.id = member_id;
  END LOOP;

  RETURN json_build_object('ok', true, 'cycle_id', cycle_id);
END;
$$;

CREATE OR REPLACE FUNCTION mark_ajo_turn_paid(p_turn_id uuid, p_admin_note text DEFAULT '')
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  cycle_row ajo_cycles%ROWTYPE;
  turn_row ajo_turns%ROWTYPE;
  current_turn_id uuid;
  collected numeric;
BEGIN
  IF NOT is_active_admin() THEN
    RAISE EXCEPTION 'Only an active administrator can mark a payout sent';
  END IF;

  SELECT * INTO cycle_row FROM ajo_cycles
  WHERE status = 'active'
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'There is no active Ajo cycle';
  END IF;

  SELECT id INTO current_turn_id FROM ajo_turns
  WHERE cycle_id = cycle_row.id AND status = 'queued'
  ORDER BY position LIMIT 1 FOR UPDATE;
  IF current_turn_id IS NULL OR current_turn_id <> p_turn_id THEN
    RAISE EXCEPTION 'Only the next member in line can be marked paid';
  END IF;

  SELECT * INTO turn_row FROM ajo_turns WHERE id = p_turn_id;
  SELECT COALESCE(SUM(amount), 0) INTO collected
  FROM contributions WHERE turn_id = p_turn_id;
  IF collected < cycle_row.payout_amount THEN
    RAISE EXCEPTION 'The current turn has not reached its payout amount';
  END IF;

  UPDATE ajo_turns
  SET status = 'paid', paid_at = now(), paid_by = auth.uid(),
      admin_note = left(trim(COALESCE(p_admin_note, '')), 500)
  WHERE id = turn_row.id;

  IF NOT EXISTS (
    SELECT 1 FROM ajo_turns WHERE cycle_id = cycle_row.id AND status = 'queued'
  ) THEN
    UPDATE ajo_cycles SET status = 'completed' WHERE id = cycle_row.id;
  END IF;

  RETURN json_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION get_ajo_turn_progress(p_turn_id uuid)
RETURNS numeric
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM profiles p
      WHERE p.id = auth.uid() AND p.status = 'active'
    ) THEN COALESCE((
      SELECT SUM(cn.amount)
      FROM contributions cn
      WHERE cn.turn_id = p_turn_id
        AND EXISTS (
          SELECT 1
          FROM ajo_turns t
          JOIN ajo_cycles c ON c.id = t.cycle_id
          WHERE c.status = 'active' AND t.status = 'queued'
            AND t.id = p_turn_id
            AND t.id = (
              SELECT t2.id FROM ajo_turns t2
              WHERE t2.cycle_id = c.id AND t2.status = 'queued'
              ORDER BY t2.position LIMIT 1
            )
        )
    ), 0)
    ELSE 0
  END;
$$;

CREATE OR REPLACE FUNCTION confirm_payment(notification_id uuid, admin_note text DEFAULT '')
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  n payment_notifications%ROWTYPE;
  active_cycle_id uuid;
  current_turn_id uuid;
BEGIN
  IF NOT is_active_admin() THEN
    RAISE EXCEPTION 'Only an active administrator can confirm payments';
  END IF;

  SELECT * INTO n FROM payment_notifications
  WHERE id = notification_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment notification not found';
  END IF;
  IF n.status <> 'pending' THEN
    RAISE EXCEPTION 'Payment has already been %', n.status;
  END IF;

  IF n.turn_id IS NOT NULL THEN
    SELECT id INTO active_cycle_id FROM ajo_cycles
    WHERE status = 'active' FOR UPDATE;
    SELECT t.id INTO current_turn_id
    FROM ajo_turns t JOIN ajo_cycles c ON c.id = t.cycle_id
    WHERE c.id = active_cycle_id AND t.status = 'queued'
    ORDER BY t.position LIMIT 1;
    IF current_turn_id IS DISTINCT FROM n.turn_id THEN
      RAISE EXCEPTION 'This payment belongs to a turn that is no longer collecting';
    END IF;
  END IF;

  UPDATE payment_notifications
  SET status = 'confirmed', reviewed_by = auth.uid(), reviewed_at = now()
  WHERE id = notification_id;

  INSERT INTO contributions (member_id, amount, type, note, created_by, turn_id)
  VALUES (n.member_id, n.amount, 'payment',
    COALESCE(NULLIF(left(trim(admin_note), 500), ''), 'Confirmed payment'),
    auth.uid(), n.turn_id);

  RETURN json_build_object('ok', true);
END;
$$;

REVOKE EXECUTE ON FUNCTION start_ajo_cycle(numeric, text, date, uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION start_ajo_cycle(numeric, text, date, uuid[]) TO authenticated;
REVOKE EXECUTE ON FUNCTION mark_ajo_turn_paid(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION mark_ajo_turn_paid(uuid, text) TO authenticated;
REVOKE EXECUTE ON FUNCTION get_ajo_turn_progress(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION get_ajo_turn_progress(uuid) TO authenticated;
REVOKE EXECUTE ON FUNCTION confirm_payment(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION confirm_payment(uuid, text) TO authenticated;
