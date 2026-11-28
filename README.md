# The Snakes of JEE

A no-build, no-dependency canvas snake game hosted on GitHub Pages.

## Global leaderboard

The global leaderboard is backed by the `neon-snake-leaderboard` Supabase project. Its schema and row-level security policies are in [`supabase/schema.sql`](supabase/schema.sql). The app uses Supabase's REST API with a public publishable key and needs no client library or build step.

If you fork the game or use another Supabase project, run `supabase/schema.sql` in that project's **SQL Editor**, then set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in `index.html` to its Project URL and **publishable** API key. Commit and push the change to `main` to deploy on GitHub Pages.

Only use the publishable key in the browser. **Never put a secret or `service_role` key in this app.** Row-level security lets visitors read the leaderboard and submit scores, but not edit or delete rows. Nicknames and scores are public, and scores are self-reported rather than cheat-proof; don't use this leaderboard for prizes or sensitive decisions.

Players choose a nickname when a run ends. The game shows the top 10 personal bests, with nickname matching case-insensitively and ties sharing a rank. Earlier runs remain in the score table, but only each nickname's highest score appears on the leaderboard. The nickname is remembered in that browser.

## Creator reset

The **Creator tools** panel clears all shared scores and resets the best score and saved nickname on the current device. It requires a 256-bit access code; the database stores only its SHA-256 hash in a private schema, and the verification function runs server-side. The creator code is not in the HTML or public repository. Keep the code private; changing it requires updating the hash in `private.creator_access_code` through the Supabase SQL Editor.
