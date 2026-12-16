begin;
insert into public.stores(id,name,slug,origin_address) values
('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Test','variant-test','{}');
insert into public.products(id,store_id,name,slug,sales_mode,publication_status) values
('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Plant','plant','variant_pack','active'),
('cccccccc-cccc-4ccc-8ccc-cccccccccccc','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Indiv','indiv','individual','active');
set local role service_role;
select set_config('request.jwt.claim.role','service_role',true);

do $$
declare vid uuid; item public.inventory_items%rowtype;
begin
  vid := public.admin_create_variant('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','SKU-001','Size M','black',
    75000,1000,200,200,400,5);
  if vid is null then raise exception 'Variant not created'; end if;
  select * into item from public.inventory_items where variant_id = vid;
  if item.on_hand <> 5 then raise exception 'Stock not set'; end if;
  if item.store_id <> 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' then raise exception 'Wrong store'; end if;

  begin
    perform public.admin_create_variant('cccccccc-cccc-4ccc-8ccc-cccccccccccc','SKU-002','Bad','black',1,1,1,1,1,1);
    raise exception 'Variant on individual product accepted' using errcode = 'XX000';
  exception when check_violation then null; end;

  begin
    perform public.admin_create_variant('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','SKU-001','Dup','black',1,1,1,1,1,1);
    raise exception 'Duplicate SKU accepted' using errcode = 'XX000';
  exception when unique_violation then null; end;

  begin
    perform public.admin_create_variant('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','SKU-003','Bad','black',1,0,1,1,1,1);
    raise exception 'Missing package accepted' using errcode = 'XX000';
  exception when invalid_parameter_value then null; end;
end $$;

-- With stock, the product becomes available in the public catalog.
do $$
declare row record;
begin
  select * into row from public.public_catalog() where slug = 'plant';
  if row is null or not row.in_stock then raise exception 'Seeded product not in stock after variant'; end if;
end $$;

reset role;
rollback;
