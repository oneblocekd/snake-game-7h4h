create extension if not exists pgcrypto with schema extensions;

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
$function$;

revoke all on function public.submit_snake_party_score(uuid, text, integer, text)
  from public, anon, authenticated;
grant execute on function public.submit_snake_party_score(uuid, text, integer, text)
  to anon;

notify pgrst, 'reload schema';
