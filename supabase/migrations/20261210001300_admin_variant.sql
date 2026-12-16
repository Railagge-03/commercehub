begin;

-- Admin variant + stock creation. Price is set here because a variant cannot be
-- sold without one (schema requires price_idr). Stock starts at the given on_hand.
create function public.admin_create_variant(
  p_product_id uuid,
  p_sku text,
  p_name text,
  p_pot_color text,
  p_price_idr bigint,
  p_package_weight_g integer,
  p_package_length_mm integer,
  p_package_width_mm integer,
  p_package_height_mm integer,
  p_on_hand integer
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  product public.products%rowtype;
  sku_id uuid;
  variant_id uuid;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_sku is null or length(btrim(p_sku)) = 0 then
    raise exception 'SKU is required' using errcode = '22023';
  end if;
  if p_name is null or length(btrim(p_name)) = 0 then
    raise exception 'Name is required' using errcode = '22023';
  end if;
  if p_pot_color is null or length(btrim(p_pot_color)) = 0 then
    raise exception 'Pot color is required' using errcode = '22023';
  end if;
  if p_price_idr is null or p_price_idr < 0 then
    raise exception 'Price must be non-negative' using errcode = '22023';
  end if;
  if p_on_hand is null or p_on_hand < 0 then
    raise exception 'Stock must be non-negative' using errcode = '22023';
  end if;
  if num_nonnulls(p_package_weight_g, p_package_length_mm, p_package_width_mm, p_package_height_mm) <> 4
    or least(p_package_weight_g, p_package_length_mm, p_package_width_mm, p_package_height_mm) <= 0 then
    raise exception 'Package measurements are required' using errcode = '22023';
  end if;

  select * into product from public.products where id = p_product_id for update;
  if not found then raise exception 'Product not found' using errcode = 'P0002'; end if;
  if product.sales_mode <> 'variant_pack' then
    raise exception 'Variants require a variant_pack product' using errcode = '23514';
  end if;

  insert into public.sku_registry (store_id, sku) values (product.store_id, btrim(p_sku)) returning id into sku_id;
  insert into public.product_variants (
    store_id, product_id, sku_id, name, pot_color, price_idr,
    package_weight_g, package_length_mm, package_width_mm, package_height_mm, active
  ) values (
    product.store_id, product.id, sku_id, btrim(p_name), btrim(p_pot_color), p_price_idr,
    p_package_weight_g, p_package_length_mm, p_package_width_mm, p_package_height_mm, true
  ) returning id into variant_id;
  insert into public.inventory_items (store_id, product_id, variant_id, on_hand)
  values (product.store_id, product.id, variant_id, p_on_hand);
  return variant_id;
end;
$$;
revoke all on function public.admin_create_variant(uuid,text,text,text,bigint,integer,integer,integer,integer,integer) from public, anon, authenticated;
grant execute on function public.admin_create_variant(uuid,text,text,text,bigint,integer,integer,integer,integer,integer) to service_role;

commit;
