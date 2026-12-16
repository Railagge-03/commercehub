begin;

insert into auth.users(id) values ('11111111-1111-4111-8111-111111111111');
insert into public.stores(id,name,slug,origin_address) values
('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Fixture A','fixture-a','{}'),
('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','Fixture B','fixture-b','{}');
insert into public.staff_profiles(user_id,store_id,display_name) values
('11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Fixture staff');

do $$
declare
  store_a uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  store_b uuid := 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
  product_a uuid;
  product_b uuid;
  individual_product uuid;
  sku_a uuid;
  sku_b uuid;
  variant_a uuid;
  listing_a uuid;
  category_b uuid;
begin
  insert into public.products(store_id,slug,name,sales_mode)
  values(store_a,'plant','Fixture plant','variant_pack') returning id into product_a;
  insert into public.products(store_id,slug,name,sales_mode)
  values(store_b,'plant','Fixture other store','variant_pack') returning id into product_b;
  insert into public.products(store_id,slug,name,sales_mode)
  values(store_a,'individual','Fixture individual','individual') returning id into individual_product;
  insert into public.sku_registry(store_id,sku) values(store_a,'FIXTURE-A') returning id into sku_a;
  insert into public.sku_registry(store_id,sku) values(store_a,'FIXTURE-B') returning id into sku_b;
  insert into public.product_variants(store_id,product_id,sku_id,name,pot_color,price_idr)
  values(store_a,product_a,sku_a,'Fixture variant','black',100) returning id into variant_a;
  insert into public.individual_listings(store_id,product_id,sku_id,name,pot_color,price_idr)
  values(store_a,individual_product,sku_b,'Fixture listing','black',100) returning id into listing_a;
  insert into public.inventory_items(store_id,product_id,variant_id,on_hand)
  values(store_a,product_a,variant_a,3);
  insert into public.inventory_items(store_id,product_id,individual_listing_id,on_hand)
  values(store_a,individual_product,listing_a,1);

  begin
    update public.product_variants set package_weight_g = 100 where id = variant_a;
    raise exception 'Partial package dimensions accepted';
  exception when check_violation then null; end;
  begin
    update public.product_variants set height_min_mm = 100 where id = variant_a;
    raise exception 'Partial height range accepted';
  exception when check_violation then null; end;
  begin
    update public.individual_listings set sku_id = sku_a where id = listing_a;
    raise exception 'SKU reused across listing tables';
  exception when unique_violation then null; end;
  begin
    update public.products set sales_mode = 'individual' where id = product_a;
    raise exception 'Product mode changed under variant';
  exception when check_violation then null; end;
  begin
    update public.product_variants set product_id = individual_product where id = variant_a;
    raise exception 'Wrong product mode accepted';
  exception when check_violation then null; end;
  begin
    update public.inventory_items set on_hand = 2 where individual_listing_id = listing_a;
    raise exception 'Individual stock above one accepted';
  exception when check_violation then null; end;
  begin
    insert into public.product_media(store_id,product_id,variant_id,storage_path,alt_text)
    values(store_a,individual_product,variant_a,'fixture/bad.jpg','Fixture');
    raise exception 'Media attached to unrelated product';
  exception when foreign_key_violation then null; end;
  insert into public.categories(store_id,name,slug) values(store_b,'Other','other') returning id into category_b;
  begin
    insert into public.product_categories values(store_a,product_a,category_b,now());
    raise exception 'Cross-store category accepted';
  exception when foreign_key_violation then null; end;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$
begin
  if (select count(*) from public.products) <> 2 then
    raise exception 'Staff catalog isolation failed';
  end if;
  insert into public.categories(store_id,name,slug)
  values('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Allowed','allowed');
  begin
    insert into public.categories(store_id,name,slug)
    values('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','Denied','denied');
    raise exception 'Cross-store staff write accepted';
  exception when insufficient_privilege then null; end;
  begin
    update public.inventory_items set on_hand = 0;
    raise exception 'Direct stock mutation accepted';
  exception when insufficient_privilege then null; end;
end;
$$;
set local role anon;
do $$
begin
  begin
    perform 1 from public.products;
    raise exception 'Anon can read raw catalog';
  exception when insufficient_privilege then null; end;
end;
$$;
reset role;
rollback;
