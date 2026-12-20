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
grant select, insert, update on table public.speaking_turns to anon;

create policy "Public can read speaking turns"
  on public.speaking_turns for select to anon using (true);
create policy "Public can create speaking turns"
  on public.speaking_turns for insert to anon with check (true);
create policy "Public can update speaking turns"
  on public.speaking_turns for update to anon using (true) with check (true);

-- Keep the latest checkpoint if requests arrive out of order.
create or replace function public.record_speaking_turn(
  p_id uuid,
  p_team_id text,
  p_person_name text,
  p_started_at timestamptz,
  p_ended_at timestamptz
) returns void
language sql
security invoker
set search_path = public
as $$
  insert into public.speaking_turns (id, team_id, person_name, started_at, ended_at)
  values (p_id, p_team_id, p_person_name, p_started_at, p_ended_at)
  on conflict (id) do update
    set ended_at = greatest(speaking_turns.ended_at, excluded.ended_at);
$$;

revoke all on function public.record_speaking_turn(uuid, text, text, timestamptz, timestamptz) from public;
grant execute on function public.record_speaking_turn(uuid, text, text, timestamptz, timestamptz) to anon;

notify pgrst, 'reload schema';
