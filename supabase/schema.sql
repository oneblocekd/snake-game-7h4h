create table if not exists public.snake_scores (
  id bigint generated always as identity primary key,
  nickname text not null check (
    nickname = btrim(nickname)
    and char_length(nickname) between 1 and 20
    and nickname !~ '[[:cntrl:]]'
  ),
  score integer not null check (score > 0),
  created_at timestamptz not null default now()
);

create index if not exists snake_scores_leaderboard_idx
  on public.snake_scores (score desc, created_at asc);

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
select id, nickname, score, created_at
from (
  select distinct on (lower(btrim(nickname)))
    id, nickname, score, created_at
  from public.snake_scores
  order by lower(btrim(nickname)), score desc, created_at asc, id asc
) personal_bests;

grant select on public.snake_leaderboard to anon;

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
  p_owner_token text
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

  insert into public.snake_scores (nickname, score)
  values (clean_nickname, p_score);

  return jsonb_build_object('status', 'ok');
end;
$function$;

revoke all on function public.submit_snake_score(text, integer, text) from public, anon, authenticated;
grant execute on function public.submit_snake_score(text, integer, text) to anon;

drop function if exists public.reset_snake_game(text);

do $cleanup$
begin
  if exists (select 1 from pg_namespace where nspname = 'private') then
    execute 'drop table if exists private.creator_access_code';
  end if;
end
$cleanup$;
