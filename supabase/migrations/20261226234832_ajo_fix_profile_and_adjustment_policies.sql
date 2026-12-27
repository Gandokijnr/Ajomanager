/*
# Fix profile update and adjustment insert rules

1. Changed policies
- `profiles`: removed the general self-update policy. Members do not edit
  their profiles in this app, and that policy let a member change their own
  expected contribution amount or status. Replaced with an admin-only update
  policy so admins can add and edit members as required.
- `contributions`: added an admin-only INSERT policy for manual balance
  adjustments made from the admin dashboard. The row must carry the admin's
  own id as `created_by`, satisfying the audit requirement (who made the
  adjustment). Payment confirmations continue to insert through the secure
  confirm_payment function.

2. Security
- Members still cannot insert, update, or delete contributions.
- Members still cannot see other members' data.
*/

DROP POLICY IF EXISTS "profiles_update_self" ON profiles;
DROP POLICY IF EXISTS "profiles_admin_update" ON profiles;
CREATE POLICY "profiles_admin_update" ON profiles
FOR UPDATE TO authenticated
USING (is_active_admin())
WITH CHECK (is_active_admin());

DROP POLICY IF EXISTS "contributions_admin_insert" ON contributions;
CREATE POLICY "contributions_admin_insert" ON contributions
FOR INSERT TO authenticated
WITH CHECK (
  is_active_admin() AND created_by = auth.uid()
);