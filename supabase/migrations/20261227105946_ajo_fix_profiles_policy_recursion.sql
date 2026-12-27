/*
# Fix infinite recursion in profiles policies

1. Problem
- The policies ON profiles queried the profiles table itself (to look up the
  caller's role), which Postgres detects as infinite recursion (42P17).
  Every read of profiles failed, including the app's own profile load and the
  account-creation function's profile write.

2. Fix
- Role now comes from the caller's session token (app_metadata.role), which
  the create-account function sets at signup — no table lookup needed.
- profiles policies rewritten with no self-referencing subqueries.
- Policies on other tables (contributions, notifications, group_settings)
  keep their profiles subqueries: with the profiles policy no longer touching
  profiles, those evaluate cleanly with no recursion.

3. Security
- Same access shape as before: members see only their own rows; admins see
  all; members cannot update profiles; only admins update group settings.
- Membership rules in confirm/reject functions unchanged.
*/

DROP POLICY IF EXISTS "profiles_select_auth" ON profiles;
DROP POLICY IF EXISTS "profiles_admin_update" ON profiles;

CREATE POLICY "profiles_select_auth" ON profiles
FOR SELECT TO authenticated
USING (
  auth.uid() = id
  OR (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
);

CREATE POLICY "profiles_admin_update" ON profiles
FOR UPDATE TO authenticated
USING ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
WITH CHECK ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');