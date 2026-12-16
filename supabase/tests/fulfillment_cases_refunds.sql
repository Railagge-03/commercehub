begin;
insert into public.stores(id,name,slug,origin_address) values
('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Fixture store','fulfillment-test','{}'),
('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','Other store','fulfillment-other','{}');
insert into auth.users(id) values ('11111111-1111-4111-8111-111111111111');
insert into public.staff_profiles(user_id,store_id,display_name,status) values
('11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Fixture staff','active');
insert into public.orders(id,store_id,public_number,access_token_hash,customer_name,customer_whatsapp,
shipping_address,subtotal_idr,tax_included_idr,shipping_idr,total_idr,shipping_provider,shipping_service,
shipping_quote_id,shipping_quote_expires_at,shipping_quote_snapshot,payment_deadline,idempotency_key)
select id,store_id,id::text,decode(repeat(token,32),'hex'),'Fixture buyer','+628123456789',
'{}',100000,0,10000,110000,'jne','REG','fixture',now()+interval '1 hour','{}',now()+interval '24 hours',id::text
from (values
('cccccccc-cccc-4ccc-8ccc-cccccccccccc'::uuid,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'::uuid,'01'),
('dddddddd-dddd-4ddd-8ddd-dddddddddddd'::uuid,'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'::uuid,'02')) as fixtures(id,store_id,token);
insert into public.payments(store_id,order_id,provider_order_id,amount_idr,status,confirmed_at)
select store_id,id,id::text,110000,'paid',now() from public.orders;
set local role service_role;
insert into public.shipments(store_id,order_id,carrier,tracking_number,estimated_delivery_date,shipped_at,updated_by)
select store_id,id,'jne','FIXTURE-TRACKING',current_date+3,now(),'11111111-1111-4111-8111-111111111111' from public.orders
where public_number='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
insert into public.cases(id,store_id,order_id,type,first_response_due_at)
select id,store_id,id,'damage_or_dead',now()+interval '24 hours' from public.orders;
insert into public.case_messages(id,store_id,case_id,author_type,body)
select id,store_id,id,'customer','Fixture complaint' from public.cases;
insert into public.case_evidence(store_id,case_id,message_id,storage_path,media_kind,mime_type,size_bytes)
select store_id,id,id,id::text,'photo','image/jpeg',100 from public.cases;
do $$
begin
  begin
    update public.shipments set carrier_delivered_at=shipped_at-interval '1 hour',delivered_published_at=now();
    raise exception 'Delivery before dispatch accepted';
  exception when check_violation then null; end;
  begin
    insert into public.cases(store_id,order_id,type,first_response_due_at)
    select store_id,id,'wrong_item',now() from public.orders;
    raise exception 'Duplicate active complaint accepted';
  exception when unique_violation then null; end;
  begin
    update public.case_evidence set message_id='dddddddd-dddd-4ddd-8ddd-dddddddddddd'
    where case_id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
    raise exception 'Evidence linked to a different complaint';
  exception when foreign_key_violation then null; end;
  begin
    update public.cases set status='closed';
    raise exception 'Closed complaint without timestamp accepted';
  exception when check_violation then null; end;
  update public.cases set status='resolved',closed_at=now(),resolution='refund';
  insert into public.refunds(store_id,order_id,case_id,amount_idr,reason)
  select store_id,id,id,110000,'complaint' from public.orders;
  begin
    insert into public.refunds(store_id,order_id,amount_idr,reason)
    select store_id,id,1,'complaint' from public.orders;
    raise exception 'Refund allocation exceeded payment';
  exception when check_violation then null; end;
  begin
    update public.refunds set status='succeeded',succeeded_at=now();
    raise exception 'Refund succeeded without transfer reference';
  exception when check_violation then null; end;
  update public.refunds set status='succeeded',succeeded_at=now(),reference='fixture-transfer';
  begin
    update public.refunds set amount_idr=1;
    raise exception 'Completed refund changed';
  exception when check_violation then null; end;
  if (select sum(amount_idr) from public.refunds) <> 220000 then raise exception 'Refund total changed'; end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$
declare t text; n integer;
begin
  foreach t in array array['shipments','cases','case_messages','case_evidence','refunds'] loop
    execute format('select count(*) from public.%I',t) into n;
    if n <> 1 then raise exception 'Staff visibility incorrect for %: %',t,n; end if;
    begin
      execute format('update public.%I set store_id=store_id',t);
      raise exception 'Direct staff mutation permitted for %',t;
    exception when insufficient_privilege then null; end;
  end loop;
end $$;
reset role;
update public.staff_profiles set status='suspended';
set local role authenticated;
do $$
declare t text; n integer;
begin
  foreach t in array array['shipments','cases','case_messages','case_evidence','refunds'] loop
    execute format('select count(*) from public.%I',t) into n;
    if n <> 0 then raise exception 'Suspended staff can read %',t; end if;
  end loop;
end $$;
set local role anon;
do $$
declare t text;
begin
  foreach t in array array['shipments','cases','case_messages','case_evidence','refunds'] loop
    begin
      execute format('select 1 from public.%I',t);
      raise exception 'Anonymous read permitted for %',t;
    exception when insufficient_privilege then null; end;
  end loop;
end $$;
reset role;
rollback;
