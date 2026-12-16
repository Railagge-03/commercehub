begin;

-- Public catalog read path. Anon has no direct table access, so these
-- security-definer functions expose only active products and safe fields.
-- Price is intentionally omitted: prices are not approved yet.
create function public.public_catalog()
returns table (
  slug text,
  name text,
  scientific_name text,
  category text,
  care_light text,
  care_watering text,
  in_stock boolean,
  inventory_item_id uuid
)
language sql stable security definer set search_path = '' as $$
  select p.slug,
         p.name,
         p.scientific_name,
         (select c.name from public.product_categories pc
            join public.categories c on c.id = pc.category_id
            where pc.product_id = p.id limit 1),
         p.care_light,
         p.care_watering,
         coalesce(inv.available, false),
         inv.item_id
  from public.products p
  left join lateral (
    select (i.on_hand - coalesce((
        select sum(r.quantity) from public.stock_reservations r
        where r.inventory_item_id = i.id and r.status = 'active'), 0)) > 0 as available,
      i.id as item_id
    from public.inventory_items i
    where i.store_id = p.store_id and i.product_id = p.id and i.active
    order by available desc
    limit 1
  ) inv on true
  where p.publication_status = 'active'
  order by p.name;
$$;
revoke all on function public.public_catalog() from public, anon, authenticated;
grant execute on function public.public_catalog() to anon, authenticated, service_role;

create function public.public_product(p_slug text)
returns table (
  slug text,
  name text,
  scientific_name text,
  description text,
  category text,
  care_light text,
  care_watering text,
  care_adaptation text,
  in_stock boolean,
  inventory_item_id uuid
)
language sql stable security definer set search_path = '' as $$
  select p.slug, p.name, p.scientific_name, p.description,
         (select c.name from public.product_categories pc
            join public.categories c on c.id = pc.category_id
            where pc.product_id = p.id limit 1),
         p.care_light, p.care_watering, p.care_adaptation,
         coalesce(inv.available, false), inv.item_id
  from public.products p
  left join lateral (
    select (i.on_hand - coalesce((
        select sum(r.quantity) from public.stock_reservations r
        where r.inventory_item_id = i.id and r.status = 'active'), 0)) > 0 as available,
      i.id as item_id
    from public.inventory_items i
    where i.store_id = p.store_id and i.product_id = p.id and i.active
    order by available desc
    limit 1
  ) inv on true
  where p.publication_status = 'active' and p.slug = p_slug;
$$;
revoke all on function public.public_product(text) from public, anon, authenticated;
grant execute on function public.public_product(text) to anon, authenticated, service_role;

commit;
