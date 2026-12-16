begin;
insert into public.stores(id,name,slug,origin_address) values
('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Test','guest-test','{}');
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
  order_row record;
  result jsonb;
  token_hash bytea := decode(repeat('ab',32),'hex');
  wrong_hash bytea := decode(repeat('cd',32),'hex');
begin
  select * into order_row from public.create_order_reservation(
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
    'Guest buyer','+628123456789','{"city":"Surabaya"}','jne','REG','quote',now()+interval '1 hour',
    '{"amount_idr":10000}',0,null,'test','guest-key-00001-abcdef','guest-order-1',token_hash,'guest-provider');

  result := public.lookup_order_by_token(token_hash);
  if result is null then raise exception 'Order not found by token'; end if;
  if result->>'public_number' <> 'guest-order-1' then raise exception 'Wrong order returned'; end if;
  if result->>'total_idr' <> '110000' then raise exception 'Wrong total'; end if;
  if result ? 'customer_name' or result ? 'customer_whatsapp' or result ? 'shipping_address' then
    raise exception 'Sanitized DTO leaked personal fields';
  end if;
  if (result->'items') is null or jsonb_array_length(result->'items') <> 1 then
    raise exception 'Items missing'; end if;

  if public.lookup_order_by_token(wrong_hash) is not null then raise exception 'Wrong token matched'; end if;

  begin
    perform public.lookup_order_by_token(decode('00','hex'));
    raise exception 'Short token accepted' using errcode = 'XX000';
  exception when invalid_parameter_value then null; end;
end;
$$;

-- Anonymous browser cannot call the RPC.
set local role anon;
do $$
begin
  begin
    perform public.lookup_order_by_token(decode(repeat('ab',32),'hex'));
    raise exception 'Anonymous invoked lookup' using errcode = 'XX000';
  exception when insufficient_privilege then null; end;
end;
$$;
reset role;
rollback;
