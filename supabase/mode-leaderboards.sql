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

notify pgrst, 'reload schema';
