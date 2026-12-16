begin;
insert into public.stores(id,name,slug,origin_address) values
('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Test','order-test','{}');
insert into public.products(id,store_id,name,slug,sales_mode,publication_status) values
('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Plant','plant','variant_pack','active');
insert into public.sku_registry(id,store_id,sku) values
('cccccccc-cccc-4ccc-8ccc-cccccccccccc','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','TEST');
insert into public.product_variants(id,store_id,product_id,sku_id,name,pot_color,price_idr,package_weight_g,package_length_mm,package_width_mm,package_height_mm) values
('dddddddd-dddd-4ddd-8ddd-dddddddddddd','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','cccccccc-cccc-4ccc-8ccc-cccccccccccc','M','black',100000,1000,200,200,400);
insert into public.inventory_items(id,store_id,product_id,variant_id,on_hand) values
('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','dddddddd-dddd-4ddd-8ddd-dddddddddddd',1);
set local role service_role;
select set_config('request.jwt.claim.role','service_role',true);
do $$
declare
  first_order record;
  repeated_order record;
  result text;
begin
  select * into first_order from public.create_order_reservation(
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
    'Test buyer','+628123456789','{"city":"Surabaya"}','jne','REG','quote',now()+interval '1 hour',
    '{"amount_idr":10000}',0,null,'test','request-key-00001','order-test-1',decode(repeat('01',32),'hex'),'provider-1');
  select * into repeated_order from public.create_order_reservation(
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
    'Test buyer','+628123456789','{"city":"Surabaya"}','jne','REG','quote',now()+interval '1 hour',
    '{"amount_idr":10000}',0,null,'test','request-key-00001','order-test-1',decode(repeat('01',32),'hex'),'provider-1');
  if first_order.order_id <> repeated_order.order_id then raise exception 'Duplicate order'; end if;
  if (select total_idr from public.orders where id = first_order.order_id) <> 110000 then raise exception 'Wrong total'; end if;
  begin
    perform public.create_order_reservation(
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
      'Test buyer','+628123456789','{}','jne','REG','quote',now()+interval '1 hour',
      '{"amount_idr":10000}',0,null,'test','request-key-00002','order-test-2',decode(repeat('02',32),'hex'),'provider-2');
    raise exception 'Reserved stock sold twice' using errcode = 'XX000';
  exception when raise_exception then null; end;
  result := public.expire_order_reservation(first_order.order_id,true);
  if result <> 'not_due' then raise exception 'Expired prematurely'; end if;
  result := public.confirm_order_payment(first_order.payment_id,'tx-test','settlement');
  if result <> 'paid' then raise exception 'Payment failed'; end if;
  result := public.confirm_order_payment(first_order.payment_id,'tx-test','settlement');
  if result <> 'duplicate' then raise exception 'Payment not idempotent'; end if;
  if (select on_hand from public.inventory_items where id='eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee') <> 0 then
    raise exception 'Sold stock was not decremented exactly once';
  end if;
end;
$$;
do $$
declare
  fresh record;
  result text;
begin
  update public.inventory_items set on_hand = 1 where id = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
  select * into fresh from public.create_order_reservation(
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
    'Test buyer','+628123456789','{}','jne','REG','quote',now()+interval '1 hour',
    '{"amount_idr":10000}',0,null,'test','request-key-00003','order-test-3',decode(repeat('03',32),'hex'),'provider-3');
  update public.orders set created_at = now()-interval '26 hours', payment_deadline = now()-interval '1 hour' where id = fresh.order_id;
  update public.stock_reservations set reserved_at = now()-interval '25 hours', expires_at = now()-interval '1 hour' where order_id = fresh.order_id;
  result := public.expire_order_reservation(fresh.order_id, null);
  if result <> 'needs_reconciliation' then raise exception 'Unknown provider state released stock'; end if;
  result := public.expire_order_reservation(fresh.order_id, true);
  if result <> 'expired' then raise exception 'Verified unpaid review cannot expire: %', result; end if;
  result := public.expire_order_reservation(fresh.order_id, true);
  if result <> 'expired' then raise exception 'Expiry is not idempotent'; end if;
  result := public.confirm_order_payment(fresh.payment_id,'late-tx','settlement');
  if result <> 'late_payment_refund_required' then raise exception 'Late payment not flagged'; end if;
  if (select on_hand from public.inventory_items where id='eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee') <> 1 then
    raise exception 'Late payment consumed released stock';
  end if;
  if (select status from public.orders where id=fresh.order_id) <> 'cancelled' then
    raise exception 'Late payment revived cancelled order';
  end if;
end;
$$;
set local role anon;
do $$
begin
  begin
    perform 1 from public.orders;
    raise exception 'Guest accessed order table';
  exception when insufficient_privilege then null; end;
end;
$$;
reset role;
rollback;
