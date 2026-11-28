create index if not exists snake_scores_monthly_leaderboard_idx
  on public.snake_scores (created_at, mode);

create or replace view public.snake_monthly_leaderboard
with (security_invoker = true)
as
with all_time_bests as (
  select distinct on (mode, lower(btrim(nickname)))
    nickname,
    lower(btrim(nickname)) as nickname_key,
    score,
    mode
  from public.snake_scores
  order by mode, lower(btrim(nickname)), score desc, created_at asc, id asc
),
monthly_bests as (
  select distinct on (mode, lower(btrim(nickname)))
    id,
    nickname,
    lower(btrim(nickname)) as nickname_key,
    score,
    created_at,
    mode
  from public.snake_scores
  where created_at >= (
    date_trunc('month', now() at time zone 'UTC') at time zone 'UTC'
  )
  order by mode, lower(btrim(nickname)), score desc, created_at asc, id asc
)
select
  monthly.id,
  monthly.nickname,
  monthly.score,
  monthly.created_at,
  monthly.mode,
  all_time.score as all_time_score
from monthly_bests as monthly
join all_time_bests as all_time
  on all_time.mode = monthly.mode
  and all_time.nickname_key = monthly.nickname_key;

grant select on public.snake_monthly_leaderboard to anon;

create index if not exists snake_party_scores_monthly_leaderboard_idx
  on public.snake_party_scores (created_at);

create or replace view public.snake_party_monthly_leaderboard
with (security_invoker = true)
as
with all_time_bests as (
  select distinct on (nickname_key)
    nickname_key,
    score
  from public.snake_party_scores
  order by nickname_key, score desc, created_at asc, id asc
),
monthly_bests as (
  select distinct on (nickname_key)
    id,
    nickname,
    nickname_key,
    score,
    created_at
  from public.snake_party_scores
  where created_at >= (
    date_trunc('month', now() at time zone 'UTC') at time zone 'UTC'
  )
  order by nickname_key, score desc, created_at asc, id asc
)
select
  monthly.id,
  monthly.nickname,
  monthly.score,
  monthly.created_at,
  all_time.score as all_time_score
from monthly_bests as monthly
join all_time_bests as all_time using (nickname_key);

grant select on public.snake_party_monthly_leaderboard to anon;

notify pgrst, 'reload schema';
