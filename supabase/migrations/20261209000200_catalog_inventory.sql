begin;

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete restrict,
  name text not null check (length(btrim(name)) > 0),
  slug text not null check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  description text,
  sort_order integer not null default 0,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (store_id, slug),
  unique (store_id, id)
);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete restrict,
  slug text not null check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text not null check (length(btrim(name)) > 0),
  scientific_name text,
  description text not null default '',
  sales_mode text not null check (sales_mode in ('variant_pack', 'individual')),
  care_light text,
  care_watering text,
  care_adaptation text,
  publication_status text not null default 'draft'
    check (publication_status in ('draft', 'active', 'archived')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (store_id, slug),
  unique (store_id, id)
);

-- SKU registry guarantees uniqueness across variant and individual listing tables.
create table public.sku_registry (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete restrict,
  sku text not null check (length(btrim(sku)) > 0),
  unique (store_id, sku),
  unique (store_id, id)
);

create table public.product_variants (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  product_id uuid not null,
  sku_id uuid not null unique,
  name text not null check (length(btrim(name)) > 0),
  size_label text check (size_label in ('S', 'M', 'L')),
  height_min_mm integer,
  height_max_mm integer,
  pot_color text not null,
  pot_type text not null default 'plastic' check (pot_type = 'plastic'),
  price_idr bigint not null check (price_idr >= 0),
  tax_included boolean not null default true,
  package_weight_g integer,
  package_length_mm integer,
  package_width_mm integer,
  package_height_mm integer,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (store_id, id),
  foreign key (store_id, product_id) references public.products(store_id, id) on delete restrict,
  foreign key (store_id, sku_id) references public.sku_registry(store_id, id) on delete restrict,
  check (
    (height_min_mm is null and height_max_mm is null)
    or (height_min_mm is not null and height_max_mm is not null and height_min_mm > 0 and height_max_mm >= height_min_mm)
  ),
  check (
    (package_weight_g is null and package_length_mm is null and package_width_mm is null and package_height_mm is null)
    or (num_nonnulls(package_weight_g, package_length_mm, package_width_mm, package_height_mm) = 4 and package_weight_g > 0 and package_length_mm > 0 and package_width_mm > 0 and package_height_mm > 0)
  )
);

create table public.individual_listings (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  product_id uuid not null,
  sku_id uuid not null unique,
  name text not null check (length(btrim(name)) > 0),
  size_label text check (size_label in ('S', 'M', 'L')),
  height_min_mm integer,
  height_max_mm integer,
  pot_color text not null,
  pot_type text not null default 'plastic' check (pot_type = 'plastic'),
  price_idr bigint not null check (price_idr >= 0),
  tax_included boolean not null default true,
  package_weight_g integer,
  package_length_mm integer,
  package_width_mm integer,
  package_height_mm integer,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (store_id, id),
  foreign key (store_id, product_id) references public.products(store_id, id) on delete restrict,
  foreign key (store_id, sku_id) references public.sku_registry(store_id, id) on delete restrict,
  check (
    (height_min_mm is null and height_max_mm is null)
    or (height_min_mm is not null and height_max_mm is not null and height_min_mm > 0 and height_max_mm >= height_min_mm)
  ),
  check (
    (package_weight_g is null and package_length_mm is null and package_width_mm is null and package_height_mm is null)
    or (num_nonnulls(package_weight_g, package_length_mm, package_width_mm, package_height_mm) = 4 and package_weight_g > 0 and package_length_mm > 0 and package_width_mm > 0 and package_height_mm > 0)
  )
);

create table public.product_categories (
  store_id uuid not null,
  product_id uuid not null,
  category_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (product_id, category_id),
  foreign key (store_id, product_id) references public.products(store_id, id) on delete cascade,
  foreign key (store_id, category_id) references public.categories(store_id, id) on delete cascade
);

create table public.product_media (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  product_id uuid not null,
  variant_id uuid,
  individual_listing_id uuid,
  storage_path text not null unique,
  alt_text text not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  foreign key (store_id, product_id) references public.products(store_id, id) on delete cascade,
  foreign key (store_id, variant_id) references public.product_variants(store_id, id) on delete cascade,
  foreign key (store_id, individual_listing_id) references public.individual_listings(store_id, id) on delete cascade,
  check (variant_id is null or individual_listing_id is null)
);

create table public.inventory_items (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  product_id uuid not null,
  variant_id uuid,
  individual_listing_id uuid,
  on_hand integer not null default 0 check (on_hand >= 0),
  low_stock_threshold integer not null default 1 check (low_stock_threshold >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (store_id, id),
  foreign key (store_id, product_id) references public.products(store_id, id) on delete restrict,
  foreign key (store_id, variant_id) references public.product_variants(store_id, id) on delete restrict,
  foreign key (store_id, individual_listing_id) references public.individual_listings(store_id, id) on delete restrict,
  check ((variant_id is not null)::integer + (individual_listing_id is not null)::integer = 1),
  check (individual_listing_id is null or on_hand <= 1)
);

create unique index inventory_variant_unique on public.inventory_items(variant_id) where variant_id is not null;
create unique index inventory_individual_unique on public.inventory_items(individual_listing_id) where individual_listing_id is not null;

create table public.inventory_adjustments (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  inventory_item_id uuid not null,
  actor_user_id uuid references auth.users(id) on delete set null,
  delta integer not null check (delta <> 0),
  channel text not null check (channel in ('website', 'whatsapp', 'marketplace', 'offline', 'correction', 'other')),
  reason text not null check (length(btrim(reason)) > 0),
  note text,
  on_hand_before integer not null check (on_hand_before >= 0),
  on_hand_after integer not null check (on_hand_after >= 0),
  created_at timestamptz not null default now(),
  foreign key (store_id, inventory_item_id) references public.inventory_items(store_id, id) on delete restrict,
  check (on_hand_after - on_hand_before = delta)
);

create index products_catalog_idx on public.products(store_id, publication_status, slug);
create index product_categories_category_idx on public.product_categories(category_id, product_id);
create index inventory_store_active_idx on public.inventory_items(store_id, active);
create index inventory_adjustments_item_created_idx on public.inventory_adjustments(inventory_item_id, created_at desc);

create trigger categories_touch_updated_at before update on public.categories
for each row execute function private.touch_updated_at();
create trigger products_touch_updated_at before update on public.products
for each row execute function private.touch_updated_at();
create trigger product_variants_touch_updated_at before update on public.product_variants
for each row execute function private.touch_updated_at();
create trigger individual_listings_touch_updated_at before update on public.individual_listings
for each row execute function private.touch_updated_at();
create trigger inventory_items_touch_updated_at before update on public.inventory_items
for each row execute function private.touch_updated_at();

create function private.validate_catalog_parent()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  parent_mode text;
begin
  select product.sales_mode into parent_mode
  from public.products as product
  where product.store_id = new.store_id and product.id = new.product_id for share;

  if parent_mode is null then
    raise exception 'Product not found in store' using errcode = '23503';
  end if;

  perform 1 from public.sku_registry where id = new.sku_id for update;
  if (tg_table_name = 'product_variants' and exists (
    select 1 from public.individual_listings where sku_id = new.sku_id
  )) or (tg_table_name = 'individual_listings' and exists (
    select 1 from public.product_variants where sku_id = new.sku_id
  )) then
    raise exception 'SKU already belongs to another listing' using errcode = '23505';
  end if;

  if tg_table_name = 'product_variants' and parent_mode <> 'variant_pack' then
    raise exception 'Variants require a variant_pack product' using errcode = '23514';
  end if;

  if tg_table_name = 'individual_listings' and parent_mode <> 'individual' then
    raise exception 'Individual listings require an individual product' using errcode = '23514';
  end if;

  return new;
end;
$$;
revoke all on function private.validate_catalog_parent() from public, anon, authenticated;

create trigger product_variants_validate_parent before insert or update of store_id, product_id, sku_id
on public.product_variants for each row execute function private.validate_catalog_parent();
create trigger individual_listings_validate_parent before insert or update of store_id, product_id, sku_id
on public.individual_listings for each row execute function private.validate_catalog_parent();

create function private.validate_inventory_item()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  expected_product_id uuid;
begin
  if new.variant_id is not null then
    select variant.product_id into expected_product_id
    from public.product_variants as variant
    where variant.store_id = new.store_id and variant.id = new.variant_id;
  else
    select listing.product_id into expected_product_id
    from public.individual_listings as listing
    where listing.store_id = new.store_id and listing.id = new.individual_listing_id;
  end if;

  if expected_product_id is null or expected_product_id <> new.product_id then
    raise exception 'Inventory product does not match its variant or listing' using errcode = '23514';
  end if;

  return new;
end;
$$;
revoke all on function private.validate_inventory_item() from public, anon, authenticated;
create trigger inventory_items_validate_parent before insert or update of store_id, product_id, variant_id, individual_listing_id
on public.inventory_items for each row execute function private.validate_inventory_item();

create function private.validate_product_category()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.products product
    join public.categories category on category.store_id = product.store_id
    where product.id = new.product_id and category.id = new.category_id
      and product.store_id = new.store_id
  ) then
    raise exception 'Product and category must belong to the same store' using errcode = '23503';
  end if;
  return new;
end;
$$;
revoke all on function private.validate_product_category() from public, anon, authenticated;
create trigger product_categories_validate_parent before insert or update on public.product_categories
for each row execute function private.validate_product_category();

do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'categories', 'products', 'sku_registry', 'product_variants', 'individual_listings',
    'product_categories', 'product_media', 'inventory_items', 'inventory_adjustments'
  ] loop
    execute format('alter table public.%I enable row level security', table_name);
    execute format('revoke all on public.%I from public, anon, authenticated', table_name);
    execute format('grant select, insert, update, delete on public.%I to authenticated', table_name);
    execute format('grant select, insert, update, delete on public.%I to service_role', table_name);
    execute format(
      'create policy %I on public.%I for all to authenticated using (private.is_active_staff(store_id)) with check (private.is_active_staff(store_id))',
      table_name || '_staff_all', table_name
    );
  end loop;
end;
$$;

-- Stock mutations will be exposed through audited RPCs with reservation locking.
alter table public.product_variants add unique (store_id, product_id, id);
alter table public.individual_listings add unique (store_id, product_id, id);
alter table public.product_media add foreign key (store_id, product_id, variant_id)
references public.product_variants(store_id, product_id, id);
alter table public.product_media add foreign key (store_id, product_id, individual_listing_id)
references public.individual_listings(store_id, product_id, id);
alter table public.inventory_items add foreign key (store_id, product_id, variant_id)
references public.product_variants(store_id, product_id, id);
alter table public.inventory_items add foreign key (store_id, product_id, individual_listing_id)
references public.individual_listings(store_id, product_id, id);

create function private.keep_product_identity()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.store_id <> old.store_id or new.sales_mode <> old.sales_mode then
    raise exception 'Store and sales mode are immutable; create a new product' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function private.keep_product_identity() from public, anon, authenticated;
create trigger products_keep_identity before update on public.products
for each row execute function private.keep_product_identity();

revoke insert, update, delete on public.inventory_items, public.inventory_adjustments
from authenticated;
revoke update, delete on public.inventory_adjustments from service_role;

commit;
