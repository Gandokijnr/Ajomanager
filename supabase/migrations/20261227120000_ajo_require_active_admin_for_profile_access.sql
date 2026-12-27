/*
  Enforce the live profile status for admin access to profile rows.

  app_metadata.role is a stale-able JWT claim. It is useful for identifying
  the account type, but it must not authorize profile reads or updates after
  an admin is deactivated. is_active_admin() is SECURITY DEFINER and performs
  the authoritative profile check without triggering profiles RLS recursion.
*/

DROP POLICY IF EXISTS "profiles_select_auth" ON profiles;
CREATE POLICY "profiles_select_auth" ON profiles
FOR SELECT TO authenticated
USING (
  auth.uid() = id
  OR is_active_admin()
);

DROP POLICY IF EXISTS "profiles_admin_update" ON profiles;
CREATE POLICY "profiles_admin_update" ON profiles
FOR UPDATE TO authenticated
USING (is_active_admin())
WITH CHECK (is_active_admin());

-- RLS controls which rows can change. Column grants also prevent an admin
-- REST request from changing identity, role, opening balance, or timestamps.
REVOKE INSERT, UPDATE ON profiles FROM authenticated;
GRANT UPDATE (full_name, phone, email, contribution_amount, status)
ON profiles TO authenticated;
