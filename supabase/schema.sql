create table if not exists public.snake_scores (
  id bigint generated always as identity primary key,
  nickname text not null check (
    nickname = btrim(nickname)
    and char_length(nickname) between 1 and 20
    and nickname !~ '[[:cntrl:]]'
  ),
  score integer not null check (score > 0),
  mode text not null default 'endless'
    check (mode in ('endless', 'timed', 'obstacles')),
  created_at timestamptz not null default now()
);

alter table public.snake_scores
  add column if not exists mode text not null default 'endless';

do $mode_constraint$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.snake_scores'::regclass
      and conname = 'snake_scores_mode_check'
  ) then
    alter table public.snake_scores
      add constraint snake_scores_mode_check
      check (mode in ('endless', 'timed', 'obstacles'));
  end if;
end
$mode_constraint$;

create index if not exists snake_scores_mode_leaderboard_idx
  on public.snake_scores (mode, score desc, created_at asc);
create index if not exists snake_scores_monthly_leaderboard_idx
  on public.snake_scores (created_at, mode);

alter table public.snake_scores enable row level security;

drop policy if exists "Anyone can read snake scores" on public.snake_scores;
create policy "Anyone can read snake scores"
  on public.snake_scores
  for select
  to anon
  using (true);

drop policy if exists "Anyone can submit snake scores" on public.snake_scores;

grant usage on schema public to anon;
revoke all on public.snake_scores from anon;
grant select on public.snake_scores to anon;
revoke all on sequence public.snake_scores_id_seq from anon;

create or replace view public.snake_leaderboard
with (security_invoker = true)
as
select id, nickname, score, created_at, mode
from (
  select distinct on (mode, lower(btrim(nickname)))
    id, nickname, score, created_at, mode
  from public.snake_scores
  order by mode, lower(btrim(nickname)), score desc, created_at asc, id asc
) personal_bests;

grant select on public.snake_leaderboard to anon;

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

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.snake_nickname_claims (
  nickname_key text primary key,
  nickname text not null,
  owner_token_hash text not null,
  created_at timestamptz not null default now(),
  check (nickname_key = lower(btrim(nickname))),
  check (
    char_length(nickname) between 1 and 20
    and nickname !~ '[[:cntrl:]]'
  )
);
alter table public.snake_nickname_claims enable row level security;
revoke all on public.snake_nickname_claims from public, anon, authenticated;

insert into public.snake_nickname_claims (nickname_key, nickname, owner_token_hash)
select lower(btrim(nickname)), nickname, 'legacy-reserved'
from public.snake_leaderboard
on conflict (nickname_key) do nothing;

create or replace function public.submit_snake_score(
  p_nickname text,
  p_score integer,
  p_owner_token text,
  p_mode text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  clean_nickname text;
  nickname_key_value text;
  supplied_token_hash text;
  stored_token_hash text;
  clean_mode text;
begin
  clean_nickname := btrim(p_nickname);
  if p_nickname is null
    or char_length(clean_nickname) not between 1 and 20
    or clean_nickname ~ '[[:cntrl:]]'
  then
    raise exception 'Choose a nickname with 1–20 characters and no control characters.'
      using errcode = '22023';
  end if;

  if p_score is null or p_score <= 0 then
    raise exception 'Score must be greater than zero.' using errcode = '22023';
  end if;

  clean_mode := lower(btrim(p_mode));
  if clean_mode is null or clean_mode not in ('endless', 'timed', 'obstacles') then
    raise exception 'Game mode must be endless, timed, or obstacles.'
      using errcode = '22023';
  end if;

  if p_owner_token is null or p_owner_token !~ '^[0-9a-f]{64}$' then
    raise exception 'Player identity is invalid.' using errcode = '22023';
  end if;

  nickname_key_value := lower(clean_nickname);
  supplied_token_hash := encode(extensions.digest(p_owner_token, 'sha256'), 'hex');

  insert into public.snake_nickname_claims (nickname_key, nickname, owner_token_hash)
  values (nickname_key_value, clean_nickname, supplied_token_hash)
  on conflict (nickname_key) do nothing;

  select owner_token_hash
  into stored_token_hash
  from public.snake_nickname_claims
  where nickname_key = nickname_key_value;

  if stored_token_hash <> supplied_token_hash then
    return jsonb_build_object('status', 'name_taken');
  end if;

  insert into public.snake_scores (nickname, score, mode)
  values (clean_nickname, p_score, clean_mode);

  return jsonb_build_object('status', 'ok');
end;
$function$;

create or replace function public.submit_snake_score(
  p_nickname text,
  p_score integer,
  p_owner_token text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $legacy_function$
begin
  return public.submit_snake_score(p_nickname, p_score, p_owner_token, 'endless');
end;
$legacy_function$;

revoke all on function public.submit_snake_score(text, integer, text, text) from public, anon, authenticated;
grant execute on function public.submit_snake_score(text, integer, text, text) to anon;
revoke all on function public.submit_snake_score(text, integer, text) from public, anon, authenticated;
grant execute on function public.submit_snake_score(text, integer, text) to anon;

create table if not exists public.snake_party_scores (
  id bigint generated always as identity primary key,
  match_id uuid not null,
  nickname text not null check (
    nickname = btrim(nickname)
    and char_length(nickname) between 1 and 20
    and nickname !~ '[[:cntrl:]]'
  ),
  nickname_key text not null check (nickname_key = lower(btrim(nickname))),
  score integer not null check (score > 0),
  created_at timestamptz not null default now(),
  unique (match_id, nickname_key)
);

create index if not exists snake_party_scores_leaderboard_idx
  on public.snake_party_scores (nickname_key, score desc, created_at asc);
create index if not exists snake_party_scores_monthly_leaderboard_idx
  on public.snake_party_scores (created_at);

alter table public.snake_party_scores enable row level security;

drop policy if exists "Anyone can read snake party scores" on public.snake_party_scores;
create policy "Anyone can read snake party scores"
  on public.snake_party_scores
  for select
  to anon
  using (true);

drop policy if exists "Anyone can submit snake party scores" on public.snake_party_scores;

revoke all on public.snake_party_scores from public, anon, authenticated;
grant select on public.snake_party_scores to anon;
revoke all on sequence public.snake_party_scores_id_seq from public, anon, authenticated;

create or replace view public.snake_party_leaderboard
with (security_invoker = true)
as
select id, nickname, score, created_at
from (
  select distinct on (nickname_key)
    id, nickname, score, created_at, nickname_key
  from public.snake_party_scores
  order by nickname_key, score desc, created_at asc, id asc
) personal_bests;

grant select on public.snake_party_leaderboard to anon;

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

create or replace function public.submit_snake_party_score(
  p_match_id uuid,
  p_nickname text,
  p_score integer,
  p_owner_token text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $party_function$
declare
  clean_nickname text;
  nickname_key_value text;
  supplied_token_hash text;
  stored_token_hash text;
begin
  clean_nickname := btrim(p_nickname);
  if p_nickname is null
    or char_length(clean_nickname) not between 1 and 20
    or clean_nickname ~ '[[:cntrl:]]'
  then
    raise exception 'Choose a nickname with 1–20 characters and no control characters.'
      using errcode = '22023';
  end if;

  if p_match_id is null then
    raise exception 'Match identity is invalid.' using errcode = '22023';
  end if;

  if p_score is null or p_score <= 0 then
    raise exception 'Score must be greater than zero.' using errcode = '22023';
  end if;

  if p_owner_token is null or p_owner_token !~ '^[0-9a-f]{64}$' then
    raise exception 'Player identity is invalid.' using errcode = '22023';
  end if;

  nickname_key_value := lower(clean_nickname);
  supplied_token_hash := encode(extensions.digest(p_owner_token, 'sha256'), 'hex');

  insert into public.snake_nickname_claims (nickname_key, nickname, owner_token_hash)
  values (nickname_key_value, clean_nickname, supplied_token_hash)
  on conflict (nickname_key) do nothing;

  select owner_token_hash
  into stored_token_hash
  from public.snake_nickname_claims
  where nickname_key = nickname_key_value;

  if stored_token_hash is distinct from supplied_token_hash then
    return jsonb_build_object('status', 'name_taken');
  end if;

  insert into public.snake_party_scores (match_id, nickname, nickname_key, score)
  values (p_match_id, clean_nickname, nickname_key_value, p_score)
  on conflict (match_id, nickname_key) do nothing;

  return jsonb_build_object('status', 'ok');
end;
$party_function$;

revoke all on function public.submit_snake_party_score(uuid, text, integer, text)
  from public, anon, authenticated;
grant execute on function public.submit_snake_party_score(uuid, text, integer, text)
  to anon;

drop function if exists public.reset_snake_game(text);

do $cleanup$
begin
  if exists (select 1 from pg_namespace where nspname = 'private') then
    execute 'drop table if exists private.creator_access_code';
  end if;
end
$cleanup$;

notify pgrst, 'reload schema';
