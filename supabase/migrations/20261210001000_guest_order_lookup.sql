begin;

-- Guest order lookup: the raw token is hashed server-side; only a sanitized DTO is
-- returned. Address, WhatsApp and token hash never leave this function.
create function public.lookup_order_by_token(p_access_token_hash bytea)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  order_row public.orders%rowtype;
  payment_row public.payments%rowtype;
  shipment_row public.shipments%rowtype;
  items jsonb;
  result jsonb;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if octet_length(p_access_token_hash) <> 32 then
    raise exception 'Invalid token' using errcode = '22023';
  end if;

  select * into order_row from public.orders
  where access_token_hash = p_access_token_hash;

  if not found then
    return null;
  end if;

  select * into payment_row from public.payments where order_id = order_row.id;
  select * into shipment_row from public.shipments where order_id = order_row.id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'name', item.product_name,
    'sku', item.sku,
    'quantity', item.quantity,
    'unit_price_idr', item.unit_price_idr
  ) order by item.created_at), '[]'::jsonb)
  into items from public.order_items item where item.order_id = order_row.id;

  result := jsonb_build_object(
    'public_number', order_row.public_number,
    'status', order_row.status,
    'subtotal_idr', order_row.subtotal_idr,
    'shipping_idr', order_row.shipping_idr,
    'total_idr', order_row.total_idr,
    'created_at', order_row.created_at,
    'paid_at', order_row.paid_at,
    'payment_status', payment_row.status,
    'shipment', case when shipment_row.id is null then null else jsonb_build_object(
      'carrier', shipment_row.carrier,
      'tracking_number', shipment_row.tracking_number,
      'delivered_at', shipment_row.delivered_published_at
    ) end,
    'items', items
  );
  return result;
end;
$$;
revoke all on function public.lookup_order_by_token(bytea) from public, anon, authenticated;
grant execute on function public.lookup_order_by_token(bytea) to service_role;

commit;
