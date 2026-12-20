-- Run once in the Supabase SQL Editor to enable public, shared speaking statistics.
-- Anyone with access to the site can read and modify these records.
create table if not exists public.speaking_turns (
  id uuid primary key,
  team_id text not null,
  person_name text not null check (char_length(person_name) between 1 and 40),
  started_at timestamptz not null,
  ended_at timestamptz not null,
  check (ended_at >= started_at)
);

create index if not exists speaking_turns_team_period_idx
  on public.speaking_turns (team_id, ended_at);

alter table public.speaking_turns enable row level security;

drop policy if exists "Public can read speaking turns" on public.speaking_turns;
drop policy if exists "Public can create speaking turns" on public.speaking_turns;
drop policy if exists "Public can update speaking turns" on public.speaking_turns;

revoke all on table public.speaking_turns from public, anon, authenticated;
grant usage on schema public to anon;
grant select on table public.speaking_turns to anon;

create policy "Public can read speaking turns"
  on public.speaking_turns for select to anon using (true);
-- Inserts and checkpoints go only through the validated RPC.
create or replace function public.record_speaking_turn(
  p_id uuid,
  p_team_id text,
  p_person_name text,
  p_started_at timestamptz,
  p_ended_at timestamptz
) returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_team_id is null or char_length(p_team_id) < 1 or char_length(p_team_id) > 100 then
    raise exception 'Invalid team id';
  end if;
  if p_person_name is null or char_length(btrim(p_person_name)) < 1 or char_length(p_person_name) > 40 then
    raise exception 'Invalid person name';
  end if;
  if p_started_at is null or p_ended_at is null or p_ended_at < p_started_at
     or p_ended_at - p_started_at > interval '25 hours'
     or p_started_at > now() + interval '5 minutes'
     or p_ended_at > now() + interval '5 minutes' then
    raise exception 'Invalid turn time';
  end if;

  insert into public.speaking_turns (id, team_id, person_name, started_at, ended_at)
  values (p_id, p_team_id, p_person_name, p_started_at, p_ended_at)
  on conflict (id) do update
    set ended_at = greatest(speaking_turns.ended_at, excluded.ended_at)
    where speaking_turns.team_id = excluded.team_id
      and speaking_turns.person_name = excluded.person_name
      and speaking_turns.started_at = excluded.started_at;
end;
$$;

revoke all on function public.record_speaking_turn(uuid, text, text, timestamptz, timestamptz) from public;
grant execute on function public.record_speaking_turn(uuid, text, text, timestamptz, timestamptz) to anon;

create or replace function public.team_speaking_statistics(
  p_team_id text,
  p_start timestamptz,
  p_exclude_id uuid default null
) returns table(person_name text, total_seconds bigint)
language sql
security definer
set search_path = public
stable
as $$
  select
    turn.person_name,
    greatest(0, sum(
      extract(epoch from (
        least(turn.ended_at, now())
        - greatest(turn.started_at, p_start)
      ))::bigint
    )) as total_seconds
  from public.speaking_turns turn
  where turn.team_id = p_team_id
    and turn.ended_at >= p_start
    and (p_exclude_id is null or turn.id <> p_exclude_id)
  group by turn.person_name
  having sum(
    extract(epoch from (
      least(turn.ended_at, now())
      - greatest(turn.started_at, p_start)
    ))
  ) > 0
  order by total_seconds desc, turn.person_name asc;
$$;

revoke all on function public.team_speaking_statistics(text, timestamptz, uuid) from public;
grant execute on function public.team_speaking_statistics(text, timestamptz, uuid) to anon;

notify pgrst, 'reload schema';
