begin;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create function private.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;
revoke all on function private.touch_updated_at() from public, anon, authenticated;

create table public.stores (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(btrim(name)) > 0),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  currency text not null default 'IDR' check (currency = 'IDR'),
  timezone text not null default 'Asia/Jakarta' check (timezone = 'Asia/Jakarta'),
  origin_address jsonb not null check (jsonb_typeof(origin_address) = 'object'),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.staff_profiles (
  user_id uuid primary key references auth.users(id) on delete restrict,
  store_id uuid not null references public.stores(id) on delete restrict,
  display_name text not null check (length(btrim(display_name)) > 0),
  status text not null default 'active' check (status in ('active', 'suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index staff_profiles_store_status_idx on public.staff_profiles(store_id, status);

create trigger stores_touch_updated_at before update on public.stores
for each row execute function private.touch_updated_at();
create trigger staff_profiles_touch_updated_at before update on public.staff_profiles
for each row execute function private.touch_updated_at();

-- Owner execution avoids recursively evaluating the staff table's own policy.
create function private.is_active_staff(target_store_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.staff_profiles as staff
    join public.stores as store on store.id = staff.store_id
    where staff.user_id = (select auth.uid())
      and staff.store_id = target_store_id
      and staff.status = 'active'
      and store.active
  );
$$;

revoke all on function private.is_active_staff(uuid) from public, anon, authenticated;
grant execute on function private.is_active_staff(uuid) to authenticated;

alter table public.stores enable row level security;
alter table public.staff_profiles enable row level security;

revoke all on public.stores, public.staff_profiles from public, anon, authenticated;
grant select on public.stores, public.staff_profiles to authenticated;
grant select, insert, update, delete on public.stores, public.staff_profiles to service_role;

create policy stores_staff_read on public.stores
for select to authenticated using (private.is_active_staff(id));
create policy staff_profiles_staff_read on public.staff_profiles
for select to authenticated using (private.is_active_staff(store_id));

commit;
