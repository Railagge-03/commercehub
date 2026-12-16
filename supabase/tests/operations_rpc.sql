begin;
insert into public.stores(id,name,slug,origin_address) values
('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Test','ops-test','{}');
insert into auth.users(id) values ('99999999-9999-4999-8999-999999999999');
insert into public.staff_profiles(user_id,store_id,display_name,status) values
('99999999-9999-4999-8999-999999999999','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Ops','active');
insert into public.products(id,store_id,name,slug,sales_mode,publication_status) values
('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Plant','plant','variant_pack','active');
insert into public.sku_registry(id,store_id,sku) values
('cccccccc-cccc-4ccc-8ccc-cccccccccccc','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','TEST');
insert into public.product_variants(id,store_id,product_id,sku_id,name,pot_color,price_idr,package_weight_g,package_length_mm,package_width_mm,package_height_mm) values
('dddddddd-dddd-4ddd-8ddd-dddddddddddd','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','cccccccc-cccc-4ccc-8ccc-cccccccccccc','M','black',100000,1000,200,200,400);
insert into public.inventory_items(id,store_id,product_id,variant_id,on_hand) values
('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','dddddddd-dddd-4ddd-8ddd-dddddddddddd',3);
set local role service_role;
select set_config('request.jwt.claim.role','service_role',true);
select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true);

do $$
declare
  order_row record;
  shipment public.shipments%rowtype;
  case_row public.cases%rowtype;
  refund public.refunds%rowtype;
  message_row public.case_messages%rowtype;
  order_id uuid;
  payment_id uuid;
begin
  select * into order_row from public.create_order_reservation(
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
    'Test buyer','+628123456789','{"city":"Surabaya"}','jne','REG','quote',now()+interval '1 hour',
    '{"amount_idr":10000}',0,null,'test','ops-key-00001-abcdef','ops-order-1',decode(repeat('10',32),'hex'),'ops-provider-1');
  order_id := order_row.order_id;
  payment_id := order_row.payment_id;

  -- Unpaid order cannot be shipped.
  begin
    perform public.create_shipment(order_id,'jne','TRACK-1',current_date+3);
    raise exception 'Unpaid order was shipped' using errcode = 'XX000';
  exception when check_violation then null; end;

  perform public.confirm_order_payment(payment_id,'ops-tx','settlement');

  -- Carrier validation.
  begin
    perform public.create_shipment(order_id,'fedex','TRACK-1',current_date+3);
    raise exception 'Unsupported carrier accepted' using errcode = 'XX000';
  exception when invalid_parameter_value then null; end;

  -- Past estimated date rejected.
  begin
    perform public.create_shipment(order_id,'jne','TRACK-1',current_date-1);
    raise exception 'Past delivery date accepted' using errcode = 'XX000';
  exception when invalid_parameter_value then null; end;

  shipment := public.create_shipment(order_id,'jne','TRACK-1',current_date+3);
  if shipment.tracking_number <> 'TRACK-1' then raise exception 'Shipment not created'; end if;
  if (select status from public.orders where id=order_id) <> 'shipped' then raise exception 'Order not shipped'; end if;

  -- Duplicate shipment rejected.
  begin
    perform public.create_shipment(order_id,'jne','TRACK-2',current_date+3);
    raise exception 'Duplicate shipment accepted' using errcode = 'XX000';
  exception when unique_violation then null; end;

  -- Delivery.
  shipment := public.record_shipment_delivery(order_id,true);
  if shipment.carrier_delivered_at is null or shipment.delivered_published_at is null then raise exception 'Delivery not recorded'; end if;
  if (select status from public.orders where id=order_id) <> 'delivered' then raise exception 'Order not delivered'; end if;

  -- Case open, duplicate, message, transition, resolve.
  case_row := public.open_case(order_id,'damage_or_dead',now()+interval '1 day');
  begin
    perform public.open_case(order_id,'wrong_item',now()+interval '1 day');
    raise exception 'Second active case accepted' using errcode = 'XX000';
  exception when unique_violation then null; end;
  message_row := public.add_case_message(case_row.id,'customer','My plant arrived damaged');
  if message_row.author_type <> 'customer' then raise exception 'Customer message wrong author'; end if;
  perform public.transition_case(case_row.id,'under_review');
  perform public.resolve_case(case_row.id,'refund');
  if (select status from public.cases where id=case_row.id) <> 'resolved' then raise exception 'Case not resolved'; end if;

  -- Message on closed case rejected.
  begin
    perform public.add_case_message(case_row.id,'customer','late message');
    raise exception 'Message on resolved case accepted' using errcode = 'XX000';
  exception when check_violation then null; end;

  -- Reopen requires reason.
  begin
    perform public.reopen_case(case_row.id,'');
    raise exception 'Reopen without reason accepted' using errcode = 'XX000';
  exception when invalid_parameter_value then null; end;
  case_row := public.reopen_case(case_row.id,'Customer disputes');
  if case_row.status <> 'open' or case_row.reopen_reason <> 'Customer disputes' then raise exception 'Case not reopened'; end if;
  perform public.resolve_case(case_row.id,'no_action');

  -- Refund flow: request, approve, process, complete with reference.
  insert into public.refunds(store_id,order_id,case_id,amount_idr,reason)
  select store_id,id,case_row.id,110000,'complaint' from public.orders where id=order_id returning * into refund;
  perform public.approve_refund(refund.id);
  perform public.process_refund(refund.id);
  -- Complete without reference rejected.
  begin
    perform public.complete_refund(refund.id,'');
    raise exception 'Completion without reference accepted' using errcode = 'XX000';
  exception when invalid_parameter_value then null; end;
  perform public.complete_refund(refund.id,'transfer-ref-1');
  if (select status from public.refunds where id=refund.id) <> 'succeeded' then raise exception 'Refund not completed'; end if;

  -- Completed refund immutable.
  begin
    perform public.approve_refund(refund.id);
    raise exception 'Completed refund was modified' using errcode = 'XX000';
  exception when check_violation then null; end;
end;
$$;

-- Refund RPCs are server-only; the audit trail must have recorded shipment/case creation.
do $$
begin
  if (select count(*) from public.audit_logs where entity_type='shipments') = 0 then
    raise exception 'Shipment audit missing'; end if;
  if (select count(*) from public.audit_logs where entity_type='cases') = 0 then
    raise exception 'Case audit missing'; end if;
end;
$$;

reset role;
rollback;
