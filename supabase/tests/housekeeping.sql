begin;
insert into public.stores(id,name,slug,origin_address) values
('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Test','hk-test','{}');
insert into public.products(id,store_id,name,slug,sales_mode,publication_status) values
('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Plant','plant','variant_pack','active');
insert into public.sku_registry(id,store_id,sku) values
('cccccccc-cccc-4ccc-8ccc-cccccccccccc','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','TEST');
insert into public.product_variants(id,store_id,product_id,sku_id,name,pot_color,price_idr,package_weight_g,package_length_mm,package_width_mm,package_height_mm) values
('dddddddd-dddd-4ddd-8ddd-dddddddddddd','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','cccccccc-cccc-4ccc-8ccc-cccccccccccc','M','black',100000,1000,200,200,400);
insert into public.inventory_items(id,store_id,product_id,variant_id,on_hand) values
('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','dddddddd-dddd-4ddd-8ddd-dddddddddddd',2);
set local role service_role;
select set_config('request.jwt.claim.role','service_role',true);

-- Order A: overdue, unpaid -> should expire.
select * into temp order_a from public.create_order_reservation(
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
  'Buyer A','+628123456789','{}','jne','REG','quote',now()+interval '1 hour',
  '{"amount_idr":10000}',0,null,'test','housekeeping-key-aaaaaa','hk-order-a',decode(repeat('a0',32),'hex'),'hk-provider-a');
-- Order B: overdue, late-confirmed -> refund request, stock not consumed.
select * into temp order_b from public.create_order_reservation(
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
  'Buyer B','+628123456789','{}','jne','REG','quote',now()+interval '1 hour',
  '{"amount_idr":10000}',0,null,'test','housekeeping-key-bbbbbb','hk-order-b',decode(repeat('b0',32),'hex'),'hk-provider-b');

update public.orders set created_at = now() - interval '26 hours', payment_deadline = now() - interval '1 hour' where id = (select order_id from order_a);
update public.stock_reservations set reserved_at = now() - interval '25 hours', expires_at = now() - interval '1 hour' where order_id = (select order_id from order_a);
update public.orders set created_at = now() - interval '26 hours', payment_deadline = now() - interval '1 hour' where id = (select order_id from order_b);
update public.stock_reservations set reserved_at = now() - interval '25 hours', expires_at = now() - interval '1 hour' where order_id = (select order_id from order_b);
-- B is paid late.
update public.payments set status='review', review_reason='late_payment' where order_id=(select order_id from order_b);

-- Evidence older than 90 days on a closed case.
insert into public.cases(id,store_id,order_id,type,status,first_response_due_at)
select gen_random_uuid(), store_id, id, 'wrong_item', 'open', now()+interval '1 day'
from public.orders where id=(select order_id from order_b);
insert into public.case_evidence(store_id,case_id,storage_path,media_kind,mime_type,size_bytes)
select store_id, id, 'stale-evidence-1', 'photo', 'image/jpeg', 100 from public.cases;
update public.cases set status='resolved', closed_at = now() - interval '91 days';

do $$
declare
  jobs record;
  a uuid := (select order_id from order_a);
  b uuid := (select order_id from order_b);
begin
  for jobs in select * from public.run_housekeeping() loop
    null;
  end loop;
  if (select status from public.orders where id=a) <> 'cancelled' then raise exception 'Overdue order not cancelled'; end if;
  if (select status from public.stock_reservations where order_id=a) <> 'expired' then raise exception 'Reservation A not expired'; end if;
  if (select count(*) from public.refunds where order_id=b and reason='late_payment') <> 1 then raise exception 'Late payment refund not enqueued'; end if;
  if (select status from public.stock_reservations where order_id=b) <> 'active' then raise exception 'Late payment released stock'; end if;
  if (select count(*) from public.case_evidence where storage_path='stale-evidence-1') <> 0 then raise exception 'Stale evidence not purged'; end if;

  -- Idempotency: second run must not duplicate refund or fail.
  for jobs in select * from public.run_housekeeping() loop
    null;
  end loop;
  if (select count(*) from public.refunds where order_id=b and reason='late_payment') <> 1 then raise exception 'Housekeeping not idempotent'; end if;
end;
$$;
reset role;
rollback;
