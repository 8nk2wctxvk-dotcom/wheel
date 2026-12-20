-- Public page visitors can read and edit the shared team configuration.
create table if not exists public.shared_wheel_state (
  id text primary key check (id = 'shared'),
  teams jsonb not null,
  updated_at timestamptz not null default now()
);

alter table public.shared_wheel_state enable row level security;

drop policy if exists "Anyone can read shared wheel state" on public.shared_wheel_state;
drop policy if exists "Anyone can create shared wheel state" on public.shared_wheel_state;
drop policy if exists "Anyone can update shared wheel state" on public.shared_wheel_state;
drop policy if exists "Public can read shared wheel state" on public.shared_wheel_state;
drop policy if exists "Public can create shared wheel state" on public.shared_wheel_state;
drop policy if exists "Public can update shared wheel state" on public.shared_wheel_state;

drop function if exists public.read_shared_wheel_state(text);
drop function if exists public.write_shared_wheel_state(text, jsonb);
drop table if exists public.shared_wheel_access;

revoke all on table public.shared_wheel_state from public, anon, authenticated;
grant usage on schema public to anon;
grant select, insert, update on table public.shared_wheel_state to anon;

create policy "Public can read shared wheel state"
  on public.shared_wheel_state
  for select
  to anon
  using (id = 'shared');

create policy "Public can create shared wheel state"
  on public.shared_wheel_state
  for insert
  to anon
  with check (id = 'shared');

create policy "Public can update shared wheel state"
  on public.shared_wheel_state
  for update
  to anon
  using (id = 'shared')
  with check (id = 'shared');

notify pgrst, 'reload schema';
