begin;

-- Shipment: staff creates shipment for a paid order, transitions shipped -> delivered,
-- and may publish a delayed carrier delivery time. Delivery does not auto-close complaints.

create function public.create_shipment(
  p_order_id uuid,
  p_carrier text,
  p_tracking_number text,
  p_estimated_delivery_date date
) returns public.shipments
language plpgsql security definer set search_path = '' as $$
declare
  order_row public.orders%rowtype;
  shipment public.shipments%rowtype;
  actor uuid := auth.uid();
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into order_row from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found' using errcode = 'P0002'; end if;
  if exists (select 1 from public.shipments where order_id = order_row.id) then
    raise exception 'Shipment already exists for this order' using errcode = '23505';
  end if;
  if order_row.status not in ('paid','processing') then
    raise exception 'Order is not ready for shipping' using errcode = '23514';
  end if;
  if p_carrier not in ('jne','jnt') then
    raise exception 'Unsupported carrier' using errcode = '22023';
  end if;
  if p_tracking_number is null or length(btrim(p_tracking_number)) = 0 then
    raise exception 'Tracking number is required' using errcode = '22023';
  end if;
  if p_estimated_delivery_date is null or p_estimated_delivery_date < (clock_timestamp() at time zone 'Asia/Jakarta')::date then
    raise exception 'Estimated delivery date must be today or later' using errcode = '22023';
  end if;
  if exists (select 1 from public.shipments where order_id = order_row.id) then
    raise exception 'Shipment already exists for this order' using errcode = '23505';
  end if;
  insert into public.shipments (store_id, order_id, carrier, tracking_number, estimated_delivery_date, shipped_at, updated_by)
  values (order_row.store_id, order_row.id, p_carrier, btrim(p_tracking_number), p_estimated_delivery_date, clock_timestamp(), actor)
  returning * into shipment;
  update public.orders set status = 'shipped' where id = order_row.id and status in ('paid','processing');
  insert into public.audit_logs (store_id, actor_user_id, actor_type, action, entity_type, entity_id, after_state)
  values (order_row.store_id, actor, 'staff', 'create', 'shipments', shipment.id, to_jsonb(shipment));
  return shipment;
end;
$$;
revoke all on function public.create_shipment(uuid,text,text,date) from public, anon, authenticated;
grant execute on function public.create_shipment(uuid,text,text,date) to service_role;

create function public.record_shipment_delivery(p_order_id uuid, p_publish boolean default true)
returns public.shipments
language plpgsql security definer set search_path = '' as $$
declare
  shipment public.shipments%rowtype;
  actor uuid := auth.uid();
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into shipment from public.shipments where order_id = p_order_id for update;
  if not found then raise exception 'Shipment not found' using errcode = 'P0002'; end if;
  if shipment.carrier_delivered_at is not null then
    return shipment;
  end if;
  update public.shipments
  set carrier_delivered_at = clock_timestamp(),
      delivered_published_at = case when p_publish then clock_timestamp() else delivered_published_at end
  where id = shipment.id returning * into shipment;
  update public.orders set status = 'delivered' where id = p_order_id and status in ('paid','processing','shipped');
  return shipment;
end;
$$;
revoke all on function public.record_shipment_delivery(uuid,boolean) from public, anon, authenticated;
grant execute on function public.record_shipment_delivery(uuid,boolean) to service_role;

-- Cases: staff opens/reopens a case, adds messages, transitions state, and resolves.
-- Complaint deadlines are advisory metadata here; the browser cannot set them.

alter table public.cases add column reopened_at timestamptz;
alter table public.cases add column reopen_reason text;

create function public.open_case(
  p_order_id uuid,
  p_type text,
  p_first_response_due_at timestamptz
) returns public.cases
language plpgsql security definer set search_path = '' as $$
declare
  order_row public.orders%rowtype;
  case_row public.cases%rowtype;
  actor uuid := auth.uid();
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_type not in ('damage_or_dead','wrong_item','missing_item','late_delivery','not_received','lost_package') then
    raise exception 'Invalid case type' using errcode = '22023';
  end if;
  select * into order_row from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found' using errcode = 'P0002'; end if;
  if exists (select 1 from public.cases where order_id = order_row.id and status not in ('closed','resolved')) then
    raise exception 'Order already has an active case' using errcode = '23505';
  end if;
  insert into public.cases (store_id, order_id, type, first_response_due_at)
  values (order_row.store_id, order_row.id, p_type, coalesce(p_first_response_due_at, clock_timestamp() + interval '1 day'))
  returning * into case_row;
  insert into public.audit_logs (store_id, actor_user_id, actor_type, action, entity_type, entity_id, after_state)
  values (order_row.store_id, actor, 'staff', 'create', 'cases', case_row.id, to_jsonb(case_row));
  return case_row;
end;
$$;
revoke all on function public.open_case(uuid,text,timestamptz) from public, anon, authenticated;
grant execute on function public.open_case(uuid,text,timestamptz) to service_role;

create function public.reopen_case(p_case_id uuid, p_reason text)
returns public.cases
language plpgsql security definer set search_path = '' as $$
declare
  case_row public.cases%rowtype;
  actor uuid := auth.uid();
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into case_row from public.cases where id = p_case_id for update;
  if not found then raise exception 'Case not found' using errcode = 'P0002'; end if;
  if case_row.status not in ('closed','resolved') then
    raise exception 'Only a closed or resolved case can be reopened' using errcode = '23514';
  end if;
  if p_reason is null or length(btrim(p_reason)) = 0 then
    raise exception 'Reopen reason is required' using errcode = '22023';
  end if;
  update public.cases
  set status = 'open', closed_at = null, reopened_at = clock_timestamp(), reopen_reason = btrim(p_reason),
      first_response_due_at = clock_timestamp() + interval '1 day'
  where id = case_row.id returning * into case_row;
  return case_row;
end;
$$;
revoke all on function public.reopen_case(uuid,text) from public, anon, authenticated;
grant execute on function public.reopen_case(uuid,text) to service_role;

create function public.add_case_message(p_case_id uuid, p_author_type text, p_body text)
returns public.case_messages
language plpgsql security definer set search_path = '' as $$
declare
  case_row public.cases%rowtype;
  message_row public.case_messages%rowtype;
  actor uuid := auth.uid();
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_author_type not in ('customer','staff','system') then
    raise exception 'Invalid author type' using errcode = '22023';
  end if;
  if p_body is null or length(btrim(p_body)) between 1 and 10000 is not true then
    raise exception 'Message body must be 1-10000 characters' using errcode = '22023';
  end if;
  select * into case_row from public.cases where id = p_case_id for update;
  if not found then raise exception 'Case not found' using errcode = 'P0002'; end if;
  if case_row.status in ('closed','resolved') then
    raise exception 'Case is closed' using errcode = '23514';
  end if;
  insert into public.case_messages (store_id, case_id, author_type, author_user_id, body)
  values (case_row.store_id, case_row.id, p_author_type,
          case when p_author_type = 'staff' then actor else null end, btrim(p_body))
  returning * into message_row;
  return message_row;
end;
$$;
revoke all on function public.add_case_message(uuid,text,text) from public, anon, authenticated;
grant execute on function public.add_case_message(uuid,text,text) to service_role;

create function public.transition_case(p_case_id uuid, p_status text)
returns public.cases
language plpgsql security definer set search_path = '' as $$
declare
  case_row public.cases%rowtype;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_status not in ('open','under_review','awaiting_customer','awaiting_return','awaiting_replacement','resolved','closed') then
    raise exception 'Invalid case status' using errcode = '22023';
  end if;
  select * into case_row from public.cases where id = p_case_id for update;
  if not found then raise exception 'Case not found' using errcode = 'P0002'; end if;
  if case_row.status in ('closed','resolved') then
    raise exception 'Case is closed' using errcode = '23514';
  end if;
  if p_status in ('resolved','closed') then
    update public.cases set status = p_status, closed_at = clock_timestamp() where id = case_row.id returning * into case_row;
  else
    update public.cases set status = p_status where id = case_row.id returning * into case_row;
  end if;
  return case_row;
end;
$$;
revoke all on function public.transition_case(uuid,text) from public, anon, authenticated;
grant execute on function public.transition_case(uuid,text) to service_role;

create function public.resolve_case(p_case_id uuid, p_resolution text)
returns public.cases
language plpgsql security definer set search_path = '' as $$
declare
  case_row public.cases%rowtype;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_resolution not in ('refund','replacement','no_action') then
    raise exception 'Invalid resolution' using errcode = '22023';
  end if;
  select * into case_row from public.cases where id = p_case_id for update;
  if not found then raise exception 'Case not found' using errcode = 'P0002'; end if;
  if case_row.status in ('closed','resolved') then
    raise exception 'Case is closed' using errcode = '23514';
  end if;
  update public.cases set status = 'resolved', resolution = p_resolution, closed_at = clock_timestamp()
  where id = case_row.id returning * into case_row;
  return case_row;
end;
$$;
revoke all on function public.resolve_case(uuid,text) from public, anon, authenticated;
grant execute on function public.resolve_case(uuid,text) to service_role;

-- Refunds: staff approves, marks processing, and completes with a transfer reference.
-- A completion is final; the trigger enforces the sum limit and immutability.

create function public.approve_refund(p_refund_id uuid)
returns public.refunds
language plpgsql security definer set search_path = '' as $$
declare
  refund public.refunds%rowtype;
  actor uuid := auth.uid();
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into refund from public.refunds where id = p_refund_id for update;
  if not found then raise exception 'Refund not found' using errcode = 'P0002'; end if;
  if refund.status <> 'requested' then
    raise exception 'Refund is not awaiting approval' using errcode = '23514';
  end if;
  update public.refunds set status = 'approved', approved_by = actor, approved_at = clock_timestamp()
  where id = refund.id returning * into refund;
  return refund;
end;
$$;
revoke all on function public.approve_refund(uuid) from public, anon, authenticated;
grant execute on function public.approve_refund(uuid) to service_role;

create function public.process_refund(p_refund_id uuid)
returns public.refunds
language plpgsql security definer set search_path = '' as $$
declare
  refund public.refunds%rowtype;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into refund from public.refunds where id = p_refund_id for update;
  if not found then raise exception 'Refund not found' using errcode = 'P0002'; end if;
  if refund.status <> 'approved' then
    raise exception 'Refund is not approved' using errcode = '23514';
  end if;
  update public.refunds set status = 'processing' where id = refund.id returning * into refund;
  return refund;
end;
$$;
revoke all on function public.process_refund(uuid) from public, anon, authenticated;
grant execute on function public.process_refund(uuid) to service_role;

create function public.complete_refund(p_refund_id uuid, p_reference text)
returns public.refunds
language plpgsql security definer set search_path = '' as $$
declare
  refund public.refunds%rowtype;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_reference is null or length(btrim(p_reference)) = 0 then
    raise exception 'Transfer reference is required' using errcode = '22023';
  end if;
  select * into refund from public.refunds where id = p_refund_id for update;
  if not found then raise exception 'Refund not found' using errcode = 'P0002'; end if;
  if refund.status not in ('approved','processing') then
    raise exception 'Refund is not ready to complete' using errcode = '23514';
  end if;
  update public.refunds set status = 'succeeded', reference = btrim(p_reference), succeeded_at = clock_timestamp()
  where id = refund.id returning * into refund;
  return refund;
end;
$$;
revoke all on function public.complete_refund(uuid,text) from public, anon, authenticated;
grant execute on function public.complete_refund(uuid,text) to service_role;

commit;
