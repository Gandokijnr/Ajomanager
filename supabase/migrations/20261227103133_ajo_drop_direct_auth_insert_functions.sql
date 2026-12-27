/*
# Replace direct auth-table inserts with Admin API function

1. Removed Functions
- `setup_first_admin` and `create_member_account` wrote directly into
  auth.users, which creates sign-in records missing their identity rows —
  sign-in then fails with "Database error querying schema". Account creation
  now happens in the `create-account` edge function via Supabase's official
  Admin API, which builds complete, signable accounts.

2. Data fix
- Deletes the broken, unsignable admin auth record and its profile created by
  the old path, restoring the first-run state so the administrator can create
  their account properly through the app.
*/

DROP FUNCTION IF EXISTS setup_first_admin(text, text, text, text);
DROP FUNCTION IF EXISTS create_member_account(text, text, text, numeric, numeric, text, text);

DELETE FROM profiles
WHERE id IN (SELECT id FROM auth.users WHERE email = 'abahgideon111@gmail.com');

DELETE FROM auth.identities WHERE user_id IN (
  SELECT id FROM auth.users WHERE email = 'abahgideon111@gmail.com'
);
DELETE FROM auth.users WHERE email = 'abahgideon111@gmail.com';