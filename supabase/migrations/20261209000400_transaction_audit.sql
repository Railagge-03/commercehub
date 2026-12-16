begin;

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id),
  actor_user_id uuid references auth.users(id) on delete set null,
  actor_type text not null check (actor_type in ('staff','system')),
  action text not null,
  entity_type text not null,
  entity_id uuid not null,
  before_state jsonb,
  after_state jsonb,
  created_at timestamptz not null default now()
);
create index audit_logs_store_created_idx on public.audit_logs(store_id, created_at desc);
create index audit_logs_entity_idx on public.audit_logs(entity_type, entity_id, created_at desc);
alter table public.audit_logs enable row level security;
revoke all on public.audit_logs from public, anon, authenticated, service_role;
grant select on public.audit_logs to authenticated, service_role;
create policy audit_staff_read on public.audit_logs for select to authenticated
using (private.is_active_staff(store_id));

-- Explicit field allowlists keep customer addresses, tokens and provider payloads out of logs.
create function private.audit_transaction_change()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  old_data jsonb;
  new_data jsonb;
  allowed_fields text[];
  old_summary jsonb;
  new_summary jsonb;
begin
  if tg_op <> 'INSERT' then old_data := to_jsonb(old); end if;
  if tg_op <> 'DELETE' then new_data := to_jsonb(new); end if;
  allowed_fields := case tg_table_name
    when 'orders' then array['status','subtotal_idr','shipping_idr','total_idr','payment_deadline','paid_at','cancelled_at']
    when 'payments' then array['status','review_reason','amount_idr','confirmed_at']
    when 'stock_reservations' then array['status','quantity','expires_at','release_reason','released_at']
    when 'inventory_items' then array['on_hand','active']
    when 'inventory_adjustments' then array['delta','channel','on_hand_before','on_hand_after']
    when 'cancellation_requests' then array['status','requested_by','reviewed_at']
  end;
  select jsonb_object_agg(key,value) into old_summary from jsonb_each(old_data) where key = any(allowed_fields);
  select jsonb_object_agg(key,value) into new_summary from jsonb_each(new_data) where key = any(allowed_fields);
  if tg_op = 'UPDATE' and old_summary is not distinct from new_summary then return new; end if;
  insert into public.audit_logs(store_id,actor_user_id,actor_type,action,entity_type,entity_id,before_state,after_state)
  values (
    (coalesce(new_data,old_data)->>'store_id')::uuid,
    auth.uid(), case when auth.uid() is null then 'system' else 'staff' end,
    lower(tg_op), tg_table_name, (coalesce(new_data,old_data)->>'id')::uuid,
    old_summary,new_summary
  );
  return coalesce(new,old);
end;
$$;
revoke all on function private.audit_transaction_change() from public, anon, authenticated, service_role;

do $$
declare table_name text;
begin
  foreach table_name in array array['orders','payments','stock_reservations','inventory_items','inventory_adjustments','cancellation_requests'] loop
    execute format('create trigger %I after insert or update or delete on public.%I for each row execute function private.audit_transaction_change()', table_name || '_audit',table_name);
  end loop;
end;
$$;

commit;
