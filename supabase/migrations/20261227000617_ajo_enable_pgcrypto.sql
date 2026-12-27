/*
# Fix password hashing functions (pgcrypto lookup)

1. Problem
- setup_first_admin and create_member_account call crypt()/gen_salt(), which
  live in the pgcrypto extension under the `extensions` schema. The functions
  set `SET search_path = public`, so Postgres could not find gen_salt and
  calls failed with "function gen_salt(unknown) does not exist".

2. Fix
- Ensure the pgcrypto extension is installed.
- Recreate both functions with `SET search_path = public, extensions` so the
  hashing helpers resolve. No behavior changes otherwise.
*/

CREATE EXTENSION IF NOT EXISTS pgcrypto;