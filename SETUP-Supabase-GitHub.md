# Dusk Drift: free shared accounts and GitHub Pages

This package uses GitHub Pages for the game page and Supabase Free for shared sign-in and player saves. Supabase's **publishable/anon key** belongs in the browser page; never put a `service_role` key in the game.

## 1. Create your Supabase project

1. Sign up at [supabase.com](https://supabase.com/dashboard) and create a new project on the Free plan.
2. In the Supabase dashboard, open **Authentication → Users** and add a user with email `sajju_admin@duskdrift.game`. Choose the password you want to use for `sajju_admin` and mark the user as confirmed if the form offers that option.
3. Open **SQL Editor → New query**, paste all of `supabase-setup.sql`, then run it. This creates the player table and protected admin tools, and adds the administrator profile/role for the user from step 2.
4. Under **Authentication** settings, turn off **Confirm email** so username-only accounts can sign in. These game accounts use generated email aliases and do not receive mail. Password reset by email is therefore unavailable.
5. Open **Project Settings → API Keys** and copy the **Project URL** and the **publishable key** (older dashboards may call it the `anon` key).

## 2. Connect the game

In `index.html`, replace the two placeholder values near the top of the main game script:

```js
const SUPABASE_URL='YOUR_SUPABASE_URL';
const SUPABASE_KEY='YOUR_SUPABASE_PUBLISHABLE_KEY';
```

Use the Project URL and publishable/anon key from step 5. These are browser-safe values; do not use the `service_role` key or your Supabase database password.

## 3. Publish with GitHub Pages

The existing repository is [footcars7/dusk-drift](https://github.com/footcars7/dusk-drift). Put the configured game file at the repository root as `index.html`. In the repository, open **Settings → Pages**, select the `main` branch and `/ (root)` as the publishing source, then save. GitHub will show the published website address on that page.

After publication, sign in as `sajju_admin` with the password from step 2. Other players can create usernames and passwords from the game; their progress and gifts are stored in Supabase and follow them between browsers.

## Notes

- The admin role is stored in Supabase and checked by database functions. Merely choosing the username `sajju_admin` does not grant admin access.
- Supabase Free may pause projects with very low database activity for a week. The project owner can resume it from the dashboard; the game data is retained.
- Passwords are handled by Supabase Auth, not stored in the game table. The username-only account design has no email-based recovery flow.
