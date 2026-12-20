-- Anyone using the public page can read and edit this shared state.
create table if not exists public.shared_wheel_state (
  id text primary key check (id = 'shared'),
  teams jsonb not null,
  updated_at timestamptz not null default now()
);

alter table public.shared_wheel_state enable row level security;

grant usage on schema public to anon;
grant select, insert, update on public.shared_wheel_state to anon;

drop policy if exists "Anyone can read shared wheel state" on public.shared_wheel_state;
create policy "Anyone can read shared wheel state"
  on public.shared_wheel_state
  for select
  to anon
  using (id = 'shared');

drop policy if exists "Anyone can create shared wheel state" on public.shared_wheel_state;
create policy "Anyone can create shared wheel state"
  on public.shared_wheel_state
  for insert
  to anon
  with check (id = 'shared');

drop policy if exists "Anyone can update shared wheel state" on public.shared_wheel_state;
create policy "Anyone can update shared wheel state"
  on public.shared_wheel_state
  for update
  to anon
  using (id = 'shared')
  with check (id = 'shared');
