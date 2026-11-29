# The Snakes of JEE

A no-build, no-dependency canvas snake game hosted on GitHub Pages.

## Android app

An Android Studio project is available in [`android/`](android/). It packages
the live GitHub Pages game in a mobile app, so website updates continue to
appear at the same link without rebuilding the app. Follow
[`android/README.md`](android/README.md) to build, test, and prepare a signed
Android App Bundle for Google Play.

## Game modes

Choose a mode before starting a run:

- **Endless** keeps the classic rules: survive as long as possible without hitting a wall or yourself.
- **Timed** gives you 60 seconds to score as much as you can.
- **Obstacles** adds randomly placed blocks that end the run on collision.

Each mode has its own monthly global leaderboard, ranked by each nickname's best score in the current UTC month. The all-time high is shown beside each monthly score. Rankings roll over automatically on the first of each month; older scores are retained for all-time highs. Best scores on the device are also tracked separately by mode.

## Rank badges

Badges are based on score and appear on the game-over screen and beside leaderboard entries: under 50 is **Bot**, 50–99 **Bronze**, 100–199 **Silver**, 200–299 **Gold**, 300–499 **Immortal**, and 500 or more **God**.

## Endless parties

Use the **Endless party** panel to create a room and share its 8-character code, or join a room with a code. Rooms support up to four players; the leader starts the match once at least two players are ready. Each player steers their own neon snake with the arrow keys, WASD, or touch controls. A collision eliminates that snake while the others continue, and the last living snake wins. Pause affects only your own snake: it stays visible as an obstacle, and fruit cannot spawn on its cells. A rotating bonus fruit appears after every five basic fruit pickups and awards extra points.

Party play uses Supabase Realtime over a native browser WebSocket, so it adds no client dependency. Each player starts with three lives, shown as hearts beside their name; each collision removes a heart and triggers a short respawn when lives remain. A player with no lives can watch while the match continues, and the match ends only after every player is out. The highest scorer is shown as the match winner. The leader enters a team name before each round; the multiplayer leaderboard stores that name with the combined team score. Its monthly ranking rolls over on the first of each UTC month and shows each team's all-time high alongside its current-month best. The leader can replay or change the team name between rounds, and finished rooms can accept players for the next round. Pausing affects only that player's snake, which remains visible as an obstacle and cannot contain fruit. Bonus fruits rotate through citrus (30 points), berry (50), and dragonfruit (100).

Multiplayer team bests have a separate monthly leaderboard and use the same device-bound name claims as solo runs. Team names are claimed by the leader's device on the first successful score submission. Run [`supabase/multiplayer-leaderboard.sql`](supabase/multiplayer-leaderboard.sql) to add multiplayer scores, then [`supabase/monthly-leaderboards.sql`](supabase/monthly-leaderboards.sql) in an existing Supabase project's **SQL Editor** to add monthly rankings. For a fresh project, [`supabase/schema.sql`](supabase/schema.sql) includes both schemas. Rooms are public to anyone with the code. The leader's browser coordinates the match, so parties are intended for casual play, not cheat-proof competition.

## Global leaderboard

The global leaderboard is backed by the `neon-snake-leaderboard` Supabase project. Its schema and row-level security policies are in [`supabase/schema.sql`](supabase/schema.sql). The app uses Supabase's REST API with a public publishable key and needs no client library or build step.

If you fork the game or use another Supabase project, run `supabase/schema.sql` in that project's **SQL Editor**, then set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in `index.html` to its Project URL and **publishable** API key. Commit and push the change to `main` to deploy on GitHub Pages.

Only use the publishable key in the browser. **Never put a secret or `service_role` key in this app.** Row-level security lets visitors read the leaderboard and submit scores, but not edit or delete rows. Nicknames and scores are public, and scores are self-reported rather than cheat-proof; don't use this leaderboard for prizes or sensitive decisions.

Players choose a nickname when a run ends. Each mode's top 10 monthly bests are matched case-insensitively, with ties sharing a rank; each entry also shows that nickname's all-time best for the mode. Each nickname is claimed by the first browser to submit it; a random device-local token lets that browser submit future scores under the same name. The token stays in local browser storage, so clearing site data loses access to that nickname. Existing leaderboard names are reserved during migration because their original devices cannot be verified. Earlier runs remain in the score table and continue to count toward all-time highs.

For a fresh project, run `supabase/schema.sql` in the Supabase SQL Editor. For an existing project, run `supabase/mode-leaderboards.sql` to add separate solo rankings, `supabase/multiplayer-leaderboard.sql` to add multiplayer scores, and `supabase/monthly-leaderboards.sql` to add the monthly views for solo and multiplayer rankings. The monthly migration keeps all existing scores, calculates all-time highs, and starts the current-month standings from scores recorded during this UTC month. The mode migration preserves existing scores and assigns them to Endless; existing nickname claims stay unchanged. A compatibility function lets older game pages continue submitting scores as Endless.
