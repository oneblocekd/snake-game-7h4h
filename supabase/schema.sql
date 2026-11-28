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
create policy "Anyone can submit snake scores"
  on public.snake_scores
  for insert
  to anon
  with check (true);

grant usage on schema public to anon;
revoke all on public.snake_scores from anon;
grant select, insert on public.snake_scores to anon;
grant usage, select on sequence public.snake_scores_id_seq to anon;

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

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.creator_access_code (
  singleton boolean primary key default true check (singleton),
  code_hash text not null
);
revoke all on private.creator_access_code from public, anon, authenticated;
alter table private.creator_access_code enable row level security;

insert into private.creator_access_code (singleton, code_hash)
values (true, '3ae4ca065a6e439698cfdaac1dd34224a52704510089d3e244e6d65e204e8021')
on conflict (singleton) do update
set code_hash = excluded.code_hash;

create or replace function public.reset_snake_game(p_code text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  stored_code_hash text;
begin
  select code_hash
  into stored_code_hash
  from private.creator_access_code
  where singleton = true;

  if stored_code_hash is null
    or p_code is null
    or encode(extensions.digest(p_code, 'sha256'), 'hex') <> stored_code_hash
  then
    return false;
  end if;

  delete from public.snake_scores;
  return true;
end;
$function$;

revoke all on function public.reset_snake_game(text) from public, anon, authenticated;
grant execute on function public.reset_snake_game(text) to anon;
