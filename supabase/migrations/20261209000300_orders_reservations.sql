begin;

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete restrict,
  public_number text not null unique,
  access_token_hash bytea not null unique check (octet_length(access_token_hash) = 32),
  customer_name text not null check (length(btrim(customer_name)) > 0),
  customer_whatsapp text not null check (customer_whatsapp ~ '^\+[1-9][0-9]{7,14}$'),
  shipping_address jsonb not null check (jsonb_typeof(shipping_address) = 'object'),
  status text not null default 'pending_payment'
    check (status in ('pending_payment','paid','processing','shipped','delivered','cancelled')),
  currency text not null default 'IDR' check (currency = 'IDR'),
  subtotal_idr bigint not null check (subtotal_idr >= 0),
  tax_included_idr bigint not null check (tax_included_idr >= 0),
  shipping_idr bigint not null check (shipping_idr >= 0),
  total_idr bigint not null check (total_idr = subtotal_idr + shipping_idr),
  tax_rate_basis_points integer check (tax_rate_basis_points is null or tax_rate_basis_points >= 0),
  tax_policy_version text,
  shipping_provider text not null check (shipping_provider in ('jne','jnt')),
  shipping_service text not null,
  shipping_quote_id text not null,
  shipping_quote_expires_at timestamptz not null,
  shipping_quote_snapshot jsonb not null check (jsonb_typeof(shipping_quote_snapshot) = 'object'),
  payment_deadline timestamptz not null,
  paid_at timestamptz,
  cancelled_at timestamptz,
  idempotency_key text not null check (length(idempotency_key) between 16 and 200),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (store_id, idempotency_key),
  unique (store_id, id),
  check (payment_deadline > created_at),
  check ((status = 'cancelled') = (cancelled_at is not null)),
  check (status not in ('paid','processing','shipped','delivered') or paid_at is not null)
);

create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  order_id uuid not null,
  inventory_item_id uuid not null,
  product_name text not null,
  scientific_name text,
  sku text not null,
  listing_name text not null,
  size_label text check (size_label in ('S','M','L')),
  pot_color text not null,
  quantity integer not null default 1 check (quantity = 1),
  unit_price_idr bigint not null check (unit_price_idr >= 0),
  tax_included_idr bigint not null check (tax_included_idr >= 0),
  weight_g integer not null check (weight_g > 0),
  length_mm integer not null check (length_mm > 0),
  width_mm integer not null check (width_mm > 0),
  height_mm integer not null check (height_mm > 0),
  created_at timestamptz not null default now(),
  foreign key (store_id, order_id) references public.orders(store_id, id) on delete restrict,
  foreign key (store_id, inventory_item_id) references public.inventory_items(store_id, id) on delete restrict,
  unique (order_id)
);

create table public.stock_reservations (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  order_id uuid not null,
  inventory_item_id uuid not null,
  quantity integer not null default 1 check (quantity = 1),
  reserved_at timestamptz not null default now(),
  expires_at timestamptz not null,
  status text not null default 'active' check (status in ('active','consumed','released','expired')),
  released_at timestamptz,
  release_reason text,
  created_at timestamptz not null default now(),
  foreign key (store_id, order_id) references public.orders(store_id, id) on delete restrict,
  foreign key (store_id, inventory_item_id) references public.inventory_items(store_id, id) on delete restrict,
  unique (order_id),
  check (expires_at = reserved_at + interval '24 hours'),
  check ((status = 'active') = (released_at is null)),
  check (status = 'active' or release_reason is not null)
);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  order_id uuid not null unique,
  provider text not null default 'midtrans' check (provider = 'midtrans'),
  provider_order_id text not null unique,
  provider_transaction_id text unique,
  amount_idr bigint not null check (amount_idr >= 0),
  currency text not null default 'IDR' check (currency = 'IDR'),
  status text not null default 'pending'
    check (status in ('pending','paid','failed','expired','cancelled','review')),
  provider_status text,
  review_reason text check (review_reason in ('provider_unknown','late_payment')),
  payment_method text,
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (store_id, order_id) references public.orders(store_id, id) on delete restrict,
  unique (store_id, id),
  check ((status = 'paid') = (confirmed_at is not null))
);

create table public.payment_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null check (provider = 'midtrans'),
  provider_event_key text not null,
  store_id uuid not null,
  order_id uuid not null,
  payment_id uuid,
  received_at timestamptz not null default now(),
  verified_at timestamptz,
  processed_at timestamptz,
  result text not null check (result in ('received','verified','rejected','processed','duplicate','needs_review')),
  payload_hash bytea not null check (octet_length(payload_hash) = 32),
  failure_code text,
  foreign key (store_id, order_id) references public.orders(store_id, id) on delete restrict,
  foreign key (store_id, payment_id) references public.payments(store_id, id) on delete restrict,
  unique (provider, provider_event_key)
);

create table public.cancellation_requests (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  order_id uuid not null,
  requested_by text not null check (requested_by in ('customer','staff','system')),
  reason text not null check (length(btrim(reason)) > 0),
  status text not null default 'requested' check (status in ('requested','approved','rejected','completed')),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  decision_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (store_id, order_id) references public.orders(store_id, id) on delete restrict,
  unique (store_id, id)
);

create unique index cancellation_one_pending_per_order
on public.cancellation_requests(order_id) where status = 'requested';

create index reservations_expiry_idx on public.stock_reservations(expires_at) where status = 'active';
create index reservations_inventory_status_idx on public.stock_reservations(inventory_item_id, status);
create index orders_store_created_idx on public.orders(store_id, created_at desc);
create index orders_store_status_created_idx on public.orders(store_id, status, created_at desc);
create index payment_events_order_received_idx on public.payment_events(order_id, received_at desc);

create trigger orders_touch_updated_at before update on public.orders
for each row execute function private.touch_updated_at();
create trigger payments_touch_updated_at before update on public.payments
for each row execute function private.touch_updated_at();
create trigger cancellation_requests_touch_updated_at before update on public.cancellation_requests
for each row execute function private.touch_updated_at();

create or replace function private.is_active_staff(target_store_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.staff_profiles staff
    join public.stores store on store.id = staff.store_id
    where staff.user_id = (select auth.uid())
      and staff.store_id = target_store_id and staff.status = 'active' and store.active
  );
$$;
revoke all on function private.is_active_staff(uuid) from public, anon, authenticated;
grant execute on function private.is_active_staff(uuid) to authenticated;

do $$
declare table_name text;
begin
  foreach table_name in array array['orders','order_items','stock_reservations','payments','payment_events','cancellation_requests'] loop
    execute format('alter table public.%I enable row level security', table_name);
    execute format('revoke all on public.%I from public, anon, authenticated', table_name);
    execute format('grant select on public.%I to authenticated', table_name);
    execute format('grant select, insert, update, delete on public.%I to service_role', table_name);
    execute format(
      'create policy %I on public.%I for select to authenticated using (private.is_active_staff(store_id))',
      table_name || '_staff_read', table_name
    );
  end loop;
end;
$$;

-- Domain writes are through narrowly scoped server-only functions, never table grants.
grant execute on function private.is_active_staff(uuid) to service_role;

create function public.create_order_reservation(
  p_store_id uuid,
  p_inventory_item_id uuid,
  p_customer_name text,
  p_customer_whatsapp text,
  p_shipping_address jsonb,
  p_shipping_provider text,
  p_shipping_service text,
  p_shipping_quote_id text,
  p_shipping_quote_expires_at timestamptz,
  p_shipping_quote_snapshot jsonb,
  p_tax_included_idr bigint,
  p_tax_rate_basis_points integer,
  p_tax_policy_version text,
  p_idempotency_key text,
  p_public_number text,
  p_access_token_hash bytea,
  p_payment_provider_order_id text
)
returns table(order_id uuid, payment_id uuid, payment_deadline timestamptz)
language plpgsql security definer set search_path = '' as $$
declare
  existing_order public.orders%rowtype;
  item public.inventory_items%rowtype;
  product public.products%rowtype;
  variant public.product_variants%rowtype;
  listing public.individual_listings%rowtype;
  v_order_id uuid;
  v_payment_id uuid;
  v_price bigint;
  v_sku text;
  v_listing_name text;
  v_size text;
  v_pot_color text;
  v_weight integer;
  v_length integer;
  v_width integer;
  v_height integer;
  v_reserved integer;
  v_deadline timestamptz;
  v_now timestamptz := clock_timestamp();
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_customer_name is null or length(btrim(p_customer_name)) = 0
    or p_customer_whatsapp !~ '^\+[1-9][0-9]{7,14}$'
    or jsonb_typeof(p_shipping_address) <> 'object'
    or jsonb_typeof(p_shipping_quote_snapshot) <> 'object'
    or p_shipping_quote_expires_at <= v_now
    or p_tax_included_idr < 0
    or octet_length(p_access_token_hash) <> 32
    or length(p_idempotency_key) not between 16 and 200
    or p_public_number is null or p_payment_provider_order_id is null
    or p_shipping_provider not in ('jne','jnt') then
    raise exception 'Invalid order input' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(p_store_id::text || ':' || p_idempotency_key, 0));
  select * into existing_order from public.orders
  where store_id = p_store_id and idempotency_key = p_idempotency_key;
  if found then
    if existing_order.access_token_hash is distinct from p_access_token_hash
      or existing_order.customer_whatsapp is distinct from p_customer_whatsapp
      or existing_order.shipping_address is distinct from p_shipping_address
      or not exists (select 1 from public.order_items oi where oi.order_id = existing_order.id and oi.inventory_item_id = p_inventory_item_id) then
      raise exception 'Idempotency key conflicts with original request' using errcode = '22023';
    end if;
    select payment.id into v_payment_id from public.payments payment where payment.order_id = existing_order.id;
    return query select existing_order.id, v_payment_id, existing_order.payment_deadline;
    return;
  end if;

  perform 1 from public.stores where id = p_store_id and active for share;
  if not found then raise exception 'Store unavailable' using errcode = 'P0002'; end if;
  select * into item from public.inventory_items inventory
  where inventory.id = p_inventory_item_id and inventory.store_id = p_store_id and inventory.active
  for update;
  if not found then raise exception 'Listing unavailable' using errcode = 'P0002'; end if;

  select * into product from public.products
  where id = item.product_id and store_id = item.store_id and publication_status = 'active';
  if not found then raise exception 'Product unavailable' using errcode = 'P0002'; end if;

  if item.variant_id is not null then
    select * into variant from public.product_variants where id = item.variant_id and active;
    if not found then raise exception 'Variant unavailable' using errcode = 'P0002'; end if;
    v_price := variant.price_idr;
    v_sku := (select sku.sku from public.sku_registry sku where sku.id = variant.sku_id);
    v_listing_name := variant.name;
    v_size := variant.size_label;
    v_pot_color := variant.pot_color;
    v_weight := variant.package_weight_g;
    v_length := variant.package_length_mm;
    v_width := variant.package_width_mm;
    v_height := variant.package_height_mm;
  else
    select * into listing from public.individual_listings where id = item.individual_listing_id and active;
    if not found then raise exception 'Listing unavailable' using errcode = 'P0002'; end if;
    v_price := listing.price_idr;
    v_sku := (select sku.sku from public.sku_registry sku where sku.id = listing.sku_id);
    v_listing_name := listing.name;
    v_size := listing.size_label;
    v_pot_color := listing.pot_color;
    v_weight := listing.package_weight_g;
    v_length := listing.package_length_mm;
    v_width := listing.package_width_mm;
    v_height := listing.package_height_mm;
  end if;

  if v_weight is null or v_length is null or v_width is null or v_height is null then
    raise exception 'Shipping package measurements are incomplete' using errcode = '22023';
  end if;
  if p_tax_included_idr > v_price then
    raise exception 'Included tax exceeds item price' using errcode = '22023';
  end if;

  if (select sales_mode from public.products where id = product.id) = 'individual'
    and (item.on_hand > 1 or item.individual_listing_id is null) then
    raise exception 'Invalid individual inventory' using errcode = '23514';
  end if;

  select coalesce(sum(reservation.quantity), 0)::integer into v_reserved
  from public.stock_reservations reservation
  where reservation.inventory_item_id = item.id and reservation.status = 'active';
  if item.on_hand - v_reserved < 1 then
    raise exception 'Out of stock' using errcode = 'P0001';
  end if;

  v_deadline := v_now + interval '24 hours';
  v_order_id := gen_random_uuid();
  insert into public.orders (
    id, store_id, public_number, access_token_hash, customer_name, customer_whatsapp,
    shipping_address, subtotal_idr, tax_included_idr, shipping_idr, total_idr,
    tax_rate_basis_points, tax_policy_version, shipping_provider, shipping_service,
    shipping_quote_id, shipping_quote_expires_at, shipping_quote_snapshot,
    payment_deadline, idempotency_key
  ) values (
    v_order_id, p_store_id, p_public_number, p_access_token_hash, btrim(p_customer_name),
    p_customer_whatsapp, p_shipping_address, v_price, p_tax_included_idr,
    (p_shipping_quote_snapshot->>'amount_idr')::bigint,
    v_price + (p_shipping_quote_snapshot->>'amount_idr')::bigint,
    p_tax_rate_basis_points, p_tax_policy_version, p_shipping_provider, p_shipping_service,
    p_shipping_quote_id, p_shipping_quote_expires_at, p_shipping_quote_snapshot,
    v_deadline, p_idempotency_key
  );

  insert into public.order_items (
    store_id, order_id, inventory_item_id, product_name, scientific_name, sku,
    listing_name, size_label, pot_color, unit_price_idr, tax_included_idr,
    weight_g, length_mm, width_mm, height_mm
  ) values (
    p_store_id, v_order_id, item.id, product.name, product.scientific_name, v_sku,
    v_listing_name, v_size, v_pot_color, v_price, p_tax_included_idr,
    v_weight, v_length, v_width, v_height
  );

  insert into public.stock_reservations(store_id, order_id, inventory_item_id, reserved_at, expires_at)
  values (p_store_id, v_order_id, item.id, v_now, v_deadline);

  insert into public.payments(store_id, order_id, provider_order_id, amount_idr)
  values (p_store_id, v_order_id, p_payment_provider_order_id, v_price + (p_shipping_quote_snapshot->>'amount_idr')::bigint)
  returning id into v_payment_id;

  return query select v_order_id, v_payment_id, v_deadline;
end;
$$;

revoke all on function public.create_order_reservation(
  uuid,uuid,text,text,jsonb,text,text,text,timestamptz,jsonb,bigint,integer,text,text,text,bytea,text
) from public, anon, authenticated;
grant execute on function public.create_order_reservation(
  uuid,uuid,text,text,jsonb,text,text,text,timestamptz,jsonb,bigint,integer,text,text,text,bytea,text
) to service_role;

create function public.apply_inventory_adjustment(
  p_inventory_item_id uuid, p_delta integer, p_channel text, p_reason text, p_note text default null
)
returns public.inventory_adjustments
language plpgsql security definer set search_path = '' as $$
declare
  item public.inventory_items%rowtype;
  reserved integer;
  actor uuid := auth.uid();
  result public.inventory_adjustments%rowtype;
begin
  select * into item from public.inventory_items where id = p_inventory_item_id for update;
  if not found or not private.is_active_staff(item.store_id) then
    raise exception 'Not authorized or item unavailable' using errcode = '42501';
  end if;
  if p_delta = 0 or p_channel not in ('website','whatsapp','marketplace','offline','correction','other')
    or p_reason is null or length(btrim(p_reason)) = 0 then
    raise exception 'Invalid adjustment' using errcode = '22023';
  end if;
  select coalesce(sum(quantity), 0)::integer into reserved
  from public.stock_reservations where inventory_item_id = item.id and status = 'active';
  if item.on_hand + p_delta < reserved then
    raise exception 'Adjustment would consume reserved stock' using errcode = '23514';
  end if;
  if item.individual_listing_id is not null and item.on_hand + p_delta > 1 then
    raise exception 'Individual listing stock cannot exceed one' using errcode = '23514';
  end if;
  update public.inventory_items set on_hand = on_hand + p_delta where id = item.id;
  insert into public.inventory_adjustments(
    store_id, inventory_item_id, actor_user_id, delta, channel, reason, note,
    on_hand_before, on_hand_after
  ) values (
    item.store_id, item.id, actor, p_delta, p_channel, btrim(p_reason), p_note,
    item.on_hand, item.on_hand + p_delta
  ) returning * into result;
  return result;
end;
$$;
revoke all on function public.apply_inventory_adjustment(uuid,integer,text,text,text) from public, anon;
grant execute on function public.apply_inventory_adjustment(uuid,integer,text,text,text) to authenticated;

create function public.confirm_order_payment(p_payment_id uuid, p_provider_transaction_id text, p_provider_status text)
returns text
language plpgsql security definer set search_path = '' as $$
declare
  payment public.payments%rowtype;
  order_row public.orders%rowtype;
  reservation public.stock_reservations%rowtype;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'Not authorized' using errcode = '42501'; end if;
  select * into payment from public.payments where id = p_payment_id for update;
  if not found then raise exception 'Payment not found' using errcode = 'P0002'; end if;
  select * into order_row from public.orders where id = payment.order_id for update;
  select * into reservation from public.stock_reservations where order_id = order_row.id for update;

  if payment.status = 'paid' then return 'duplicate'; end if;
  if p_provider_transaction_id is null or length(p_provider_transaction_id) = 0 then
    raise exception 'Provider transaction reference required' using errcode = '22023';
  end if;

  if order_row.status = 'cancelled' or reservation.status in ('expired','released')
    or clock_timestamp() > order_row.payment_deadline then
    update public.payments set status = 'review', review_reason = 'late_payment', provider_status = p_provider_status,
      provider_transaction_id = p_provider_transaction_id where id = payment.id;
    return 'late_payment_refund_required';
  end if;

  if reservation.status <> 'active' then
    raise exception 'Reservation is not active' using errcode = '23514';
  end if;

  update public.inventory_items set on_hand = on_hand - reservation.quantity
  where id = reservation.inventory_item_id and on_hand >= reservation.quantity;
  if not found then raise exception 'Inventory inconsistent' using errcode = '23514'; end if;

  update public.payments set status = 'paid', review_reason = null, provider_status = p_provider_status,
    provider_transaction_id = p_provider_transaction_id, confirmed_at = clock_timestamp()
  where id = payment.id;
  update public.orders set status = 'paid', paid_at = clock_timestamp() where id = order_row.id;
  update public.stock_reservations set status = 'consumed', released_at = clock_timestamp(),
    release_reason = 'payment_confirmed' where id = reservation.id;
  return 'paid';
end;
$$;
revoke all on function public.confirm_order_payment(uuid,text,text) from public, anon, authenticated;
grant execute on function public.confirm_order_payment(uuid,text,text) to service_role;

create function public.expire_order_reservation(p_order_id uuid, p_provider_verified_unpaid boolean)
returns text
language plpgsql security definer set search_path = '' as $$
declare
  order_row public.orders%rowtype;
  payment public.payments%rowtype;
  reservation public.stock_reservations%rowtype;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'Not authorized' using errcode = '42501'; end if;
  select * into payment from public.payments where order_id = p_order_id for update;
  select * into order_row from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found' using errcode = 'P0002'; end if;
  select * into reservation from public.stock_reservations where order_id = order_row.id for update;
  if reservation.status <> 'active' then return reservation.status; end if;
  if clock_timestamp() < order_row.payment_deadline then return 'not_due'; end if;
  if payment.status = 'paid' then return 'paid'; end if;
  if p_provider_verified_unpaid is distinct from true
    or (payment.status = 'review' and payment.review_reason is distinct from 'provider_unknown') then
    update public.payments set status = 'review', review_reason = 'provider_unknown'
    where id = payment.id and status = 'pending';
    return 'needs_reconciliation';
  end if;

  update public.stock_reservations set status = 'expired', released_at = clock_timestamp(),
    release_reason = 'payment_deadline_unpaid' where id = reservation.id;
  update public.payments set status = 'expired', review_reason = null, provider_status = 'verified_unpaid'
  where id = payment.id and status in ('pending','review');
  update public.orders set status = 'cancelled', cancelled_at = clock_timestamp()
  where id = order_row.id and status = 'pending_payment';
  return 'expired';
end;
$$;
revoke all on function public.expire_order_reservation(uuid,boolean) from public, anon, authenticated;
grant execute on function public.expire_order_reservation(uuid,boolean) to service_role;

commit;
