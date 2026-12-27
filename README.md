# Nuxt Minimal Starter

Look at the [Nuxt documentation](https://nuxt.com/docs/getting-started/introduction) to learn more.

## Setup

Make sure to install dependencies:

```bash
# npm
npm install

# pnpm
pnpm install

# yarn
yarn install

# bun
bun install
```

## Development Server

Start the development server on `http://localhost:3000`:

```bash
# npm
npm run dev

# pnpm
pnpm dev

# yarn
yarn dev

# bun
bun run dev
```

## Production

Build the application for production:

```bash
# npm
npm run build

# pnpm
pnpm build

# yarn
yarn build

# bun
bun run build
```

Locally preview production build:

```bash
# npm
npm run preview

# pnpm
pnpm preview

# yarn
yarn preview

# bun
bun run preview
```

## Admin registration

The unlisted registration page is available at `/admin/register` (for example,
`http://localhost:3000/admin/register` during development). It is marked
`noindex` and requires an invite code validated by the Supabase Edge Function.
Share the URL and code only with the intended administrator.

Before registering an administrator, set `ADMIN_REGISTRATION_CODE` as a secret
for the Supabase project in the Supabase Dashboard under **Edge Functions >
Secrets**, then deploy the `create-account` function. Do not put this code in
the frontend `.env` file. The first admin can register while no admin exists;
creating additional admins requires an active admin session as well as the
invite code.

Member passwords are generated securely and shown to the admin once when the
account is created. From a member profile, an active admin can generate a new
temporary password; this immediately replaces the old password and is shown
only while that profile is open. Deploy the `reset-member-password` Edge
Function with JWT verification enabled. Passwords are never stored in plaintext.

Check out the [deployment documentation](https://nuxt.com/docs/getting-started/deployment) for more information.
