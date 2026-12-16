-- Run against a disposable local Supabase database after migrations.
begin;

insert into auth.users (id) values
  ('11111111-1111-4111-8111-111111111111'),
  ('22222222-2222-4222-8222-222222222222'),
  ('33333333-3333-4333-8333-333333333333');
insert into public.stores (id, name, slug, origin_address) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'Test store A', 'test-a', '{}'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'Test store B', 'test-b', '{}');
insert into public.staff_profiles (user_id, store_id, display_name, status) values
  ('11111111-1111-4111-8111-111111111111', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'Active staff', 'active'),
  ('22222222-2222-4222-8222-222222222222', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'Suspended staff', 'suspended');

set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
do $$
begin
  if (select count(*) from public.stores) <> 1 then
    raise exception 'Active staff must see only their store';
  end if;
  if (select count(*) from public.staff_profiles) <> 2 then
    raise exception 'Active staff must read staff for their store';
  end if;
  begin
    update public.staff_profiles set status = 'active';
    raise exception 'Client must not manage staff privileges';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);
do $$
begin
  if exists (select 1 from public.stores) or exists (select 1 from public.staff_profiles) then
    raise exception 'Suspended staff must have no access';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', '33333333-3333-4333-8333-333333333333', true);
do $$
begin
  if exists (select 1 from public.stores) or exists (select 1 from public.staff_profiles) then
    raise exception 'Auth users without a staff profile must have no access';
  end if;
end;
$$;

set local role anon;
do $$
begin
  begin
    perform 1 from public.stores;
    raise exception 'Anonymous users must not read origin addresses';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;
rollback;
