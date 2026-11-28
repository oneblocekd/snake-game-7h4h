# The Snakes of JEE

A no-build, no-dependency canvas snake game hosted on GitHub Pages.

## Game modes

Choose a mode before starting a run:

- **Endless** keeps the classic rules: survive as long as possible without hitting a wall or yourself.
- **Timed** gives you 60 seconds to score as much as you can.
- **Obstacles** adds randomly placed blocks that end the run on collision.

Each mode has its own global leaderboard, showing each nickname's personal best for that mode. Best scores on the device are also tracked separately by mode.

## Rank badges

Badges are based on score and appear on the game-over screen and beside leaderboard entries: under 50 is **Bot**, 50–99 **Bronze**, 100–199 **Silver**, 200–299 **Gold**, 300–499 **Immortal**, and 500 or more **God**.

## Global leaderboard

The global leaderboard is backed by the `neon-snake-leaderboard` Supabase project. Its schema and row-level security policies are in [`supabase/schema.sql`](supabase/schema.sql). The app uses Supabase's REST API with a public publishable key and needs no client library or build step.

If you fork the game or use another Supabase project, run `supabase/schema.sql` in that project's **SQL Editor**, then set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in `index.html` to its Project URL and **publishable** API key. Commit and push the change to `main` to deploy on GitHub Pages.

Only use the publishable key in the browser. **Never put a secret or `service_role` key in this app.** Row-level security lets visitors read the leaderboard and submit scores, but not edit or delete rows. Nicknames and scores are public, and scores are self-reported rather than cheat-proof; don't use this leaderboard for prizes or sensitive decisions.

Players choose a nickname when a run ends. Each mode's top 10 personal bests are matched case-insensitively, with ties sharing a rank. Each nickname is claimed by the first browser to submit it; a random device-local token lets that browser submit future scores under the same name. The token stays in local browser storage, so clearing site data loses access to that nickname. Existing leaderboard names are reserved during migration because their original devices cannot be verified. Earlier runs remain in the score table, but only each nickname's highest score per mode appears on that mode's leaderboard.

For a fresh project, run `supabase/schema.sql` in the Supabase SQL Editor. For an existing project, run `supabase/mode-leaderboards.sql` to add separate rankings. This migration preserves existing scores and assigns them to Endless; existing nickname claims stay unchanged. A compatibility function lets older game pages continue submitting scores as Endless.
