/*
# Ajo management core schema

1. New Tables
- `profiles` — one row per person on the platform.
  - `id` (uuid, primary key, matches the auth user id)
  - `full_name` (text, not null)
  - `phone` (text, not null)
  - `email` (text, nullable — login email, also stored in auth)
  - `role` (text, not null, either 'admin' or 'member', default 'member')
  - `contribution_amount` (numeric, the agreed periodic contribution; 0 for admins)
  - `opening_balance` (numeric, past contributions brought in at registration, default 0)
  - `status` (text, not null, either 'active' or 'inactive', default 'active')
  - `created_at` (timestamp)

- `group_settings` — single row with the group's bank account details.
  - `id` (integer primary key, always 1)
  - `bank_name`, `account_name`, `account_number` (text)
  - `updated_at` (timestamp)

- `contributions` — ledger of confirmed money. Created by the system when the
  admin confirms a payment, and used for opening balances and admin adjustments.
  - `id` (uuid, primary key)
  - `member_id` (uuid, references profiles)
  - `amount` (numeric, not null)
  - `type` (text: 'payment' | 'opening' | 'adjustment')
  - `note` (text, reason/description)
  - `created_by` (uuid, admin who recorded it)
  - `created_at` (timestamp)

- `payment_notifications` — a member's report that they transferred money.
  - `id` (uuid, primary key)
  - `member_id` (uuid, references profiles)
  - `amount` (numeric, not null)
  - `payment_date` (date, not null)
  - `reference` (text, optional transaction reference)
  - `receipt_path` (text, optional storage path of uploaded receipt)
  - `status` (text: 'pending' | 'confirmed' | 'rejected', default 'pending')
  - `reviewed_by` (uuid, admin who reviewed)
  - `reviewed_at` (timestamp)
  - `created_at` (timestamp)

2. Security
- RLS enabled on all four tables.
- Every table locked to `authenticated` only; no anon access.
- Members read only their own profile, contributions, and payment notifications.
- Members cannot write to `contributions` at all — only admins can.
- Members can insert payment notifications for themselves only, and only while
  active. They can update nothing; admins review through the admin flows.
- Admins identified by `role = 'admin'` in profiles (app metadata mirror kept
  in sync; no SECURITY DEFINER escalation path exists for members).
- Bank details readable by all authenticated users, writable by admins only.

3. Important notes
- `payment_notifications.member_id` has a DEFAULT of auth.uid() so member
  inserts can omit it.
- Confirmed payments are never deleted; there is no DELETE policy on
  `contributions` or on confirmed rows.
*/

CREATE TABLE IF NOT EXISTS profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text NOT NULL,
  phone text NOT NULL,
  email text,
  role text NOT NULL DEFAULT 'member' CHECK (role IN ('admin', 'member')),
  contribution_amount numeric NOT NULL DEFAULT 0 CHECK (contribution_amount >= 0),
  opening_balance numeric NOT NULL DEFAULT 0 CHECK (opening_balance >= 0),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS group_settings (
  id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  bank_name text NOT NULL DEFAULT '',
  account_name text NOT NULL DEFAULT '',
  account_number text NOT NULL DEFAULT '',
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS contributions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  member_id uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  amount numeric NOT NULL CHECK (amount > 0),
  type text NOT NULL DEFAULT 'payment' CHECK (type IN ('payment', 'opening', 'adjustment')),
  note text NOT NULL DEFAULT '',
  created_by uuid REFERENCES profiles(id),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS payment_notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  member_id uuid NOT NULL DEFAULT auth.uid() REFERENCES profiles(id) ON DELETE CASCADE,
  amount numeric NOT NULL CHECK (amount > 0),
  payment_date date NOT NULL,
  reference text NOT NULL DEFAULT '',
  receipt_path text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'rejected')),
  reviewed_by uuid REFERENCES profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_contributions_member ON contributions(member_id);
CREATE INDEX IF NOT EXISTS idx_notifications_member ON payment_notifications(member_id);
CREATE INDEX IF NOT EXISTS idx_notifications_status ON payment_notifications(status);

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE group_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE contributions ENABLE ROW LEVEL SECURITY;
ALTER TABLE payment_notifications ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE ON profiles TO authenticated;
GRANT SELECT, UPDATE ON group_settings TO authenticated;
GRANT SELECT ON contributions TO authenticated;
GRANT SELECT, INSERT ON payment_notifications TO authenticated;

DROP POLICY IF EXISTS "profiles_select_auth" ON profiles;
CREATE POLICY "profiles_select_auth" ON profiles
FOR SELECT TO authenticated
USING (
  auth.uid() = id
  OR EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin' AND p.status = 'active'
  )
);

DROP POLICY IF EXISTS "profiles_update_self" ON profiles;
CREATE POLICY "profiles_update_self" ON profiles
FOR UPDATE TO authenticated
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id AND role = 'member');

DROP POLICY IF EXISTS "group_settings_select" ON group_settings;
CREATE POLICY "group_settings_select" ON group_settings
FOR SELECT TO authenticated
USING (true);

DROP POLICY IF EXISTS "group_settings_admin_update" ON group_settings;
CREATE POLICY "group_settings_admin_update" ON group_settings
FOR UPDATE TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin' AND p.status = 'active'
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin' AND p.status = 'active'
  )
);

DROP POLICY IF EXISTS "contributions_select_scoped" ON contributions;
CREATE POLICY "contributions_select_scoped" ON contributions
FOR SELECT TO authenticated
USING (
  auth.uid() = member_id
  OR EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin' AND p.status = 'active'
  )
);

DROP POLICY IF EXISTS "notifications_select_scoped" ON payment_notifications;
CREATE POLICY "notifications_select_scoped" ON payment_notifications
FOR SELECT TO authenticated
USING (
  auth.uid() = member_id
  OR EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin' AND p.status = 'active'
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
);

DROP POLICY IF EXISTS "notifications_admin_update" ON payment_notifications;
CREATE POLICY "notifications_admin_update" ON payment_notifications
FOR UPDATE TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin' AND p.status = 'active'
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin' AND p.status = 'active'
  )
);