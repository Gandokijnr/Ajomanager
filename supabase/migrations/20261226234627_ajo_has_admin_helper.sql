/*
# Add has_admin helper

1. New Functions
- `has_admin()` — returns true if at least one admin profile exists. Used by
  the login screen to decide between first-time admin setup and normal sign-in.

2. Security
- SECURITY DEFINER so it can read profiles before any session exists.
- Callable by everyone (anon included) — it exposes only a yes/no flag and is
  needed on the login screen. Revoked from PUBLIC first, granted explicitly.
*/

CREATE OR REPLACE FUNCTION has_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE role = 'admin');
$$;

REVOKE EXECUTE ON FUNCTION has_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION has_admin() TO anon, authenticated;