-- Anyone holding the invite link can read and edit shared team data.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.shared_wheel_access (
  id text primary key check (id = 'shared'),
  token_hash text not null
);

create table if not exists public.shared_wheel_state (
  id text primary key check (id = 'shared'),
  teams jsonb not null,
  updated_at timestamptz not null default now()
);

alter table public.shared_wheel_access enable row level security;
alter table public.shared_wheel_state enable row level security;

drop policy if exists "Anyone can read shared wheel state" on public.shared_wheel_state;
drop policy if exists "Anyone can create shared wheel state" on public.shared_wheel_state;
drop policy if exists "Anyone can update shared wheel state" on public.shared_wheel_state;

revoke all on table public.shared_wheel_access from public, anon, authenticated;
revoke all on table public.shared_wheel_state from public, anon, authenticated;
grant usage on schema public to anon;

insert into public.shared_wheel_access (id, token_hash)
values ('shared', 'ab37e2e2307d9cfbf96d8651ce74d3bb40c0589e04815dc97acb0c13df83f153')
on conflict (id) do update
set token_hash = excluded.token_hash;

create or replace function public.read_shared_wheel_state(p_access_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  expected_hash text;
  shared_teams jsonb;
begin
  select access.token_hash into expected_hash
  from public.shared_wheel_access as access
  where access.id = 'shared';

  if expected_hash is null
    or expected_hash <> pg_catalog.encode(
      extensions.digest(pg_catalog.convert_to(coalesce(p_access_token, ''), 'UTF8'), 'sha256'),
      'hex'
    ) then
    raise exception 'Invalid invitation link' using errcode = '42501';
  end if;

  select state.teams into shared_teams
  from public.shared_wheel_state as state
  where state.id = 'shared';

  return shared_teams;
end;
$function$;

create or replace function public.write_shared_wheel_state(p_access_token text, p_teams jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  expected_hash text;
begin
  select access.token_hash into expected_hash
  from public.shared_wheel_access as access
  where access.id = 'shared';

  if expected_hash is null
    or expected_hash <> pg_catalog.encode(
      extensions.digest(pg_catalog.convert_to(coalesce(p_access_token, ''), 'UTF8'), 'sha256'),
      'hex'
    ) then
    raise exception 'Invalid invitation link' using errcode = '42501';
  end if;

  if p_teams is null or pg_catalog.jsonb_typeof(p_teams) <> 'array'
    or pg_catalog.jsonb_array_length(p_teams) < 1
    or pg_catalog.jsonb_array_length(p_teams) > 100 then
    raise exception 'Invalid team data' using errcode = '22023';
  end if;

  insert into public.shared_wheel_state (id, teams, updated_at)
  values ('shared', p_teams, pg_catalog.now())
  on conflict (id) do update
  set teams = excluded.teams, updated_at = pg_catalog.now();
end;
$function$;

revoke all on function public.read_shared_wheel_state(text) from public, anon, authenticated;
revoke all on function public.write_shared_wheel_state(text, jsonb) from public, anon, authenticated;
grant execute on function public.read_shared_wheel_state(text) to anon;
grant execute on function public.write_shared_wheel_state(text, jsonb) to anon;

notify pgrst, 'reload schema';
