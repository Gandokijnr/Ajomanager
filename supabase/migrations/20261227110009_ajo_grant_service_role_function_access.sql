/*
# Grant service_role access for the create-account function

1. Problem
- The create-account edge function writes profiles and contributions using
  the service role. service_role bypasses RLS but NOT table grants, and those
  tables only had grants for anon/authenticated. The function's profile
  write failed with permission denied, leaving auth users without profiles.

2. Security changes
- Grants service_role the privileges the function uses: INSERT/UPDATE/SELECT
  on profiles, INSERT on contributions (plus SELECT for its existence check).
- No changes to anon/authenticated policies or grants.
*/

GRANT SELECT, INSERT, UPDATE ON profiles TO service_role;
GRANT SELECT, INSERT ON contributions TO service_role;