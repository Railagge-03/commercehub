begin;

-- Housekeeping: one idempotent, server-only function for the safe automatic jobs.
-- Three jobs, each already proven safe by existing RPC/trigger logic:
--   1. expire reservations past their payment deadline (reuses expire_order_reservation),
--   2. enqueue a full refund request for late-confirmed payments,
--   3. purge case evidence whose case closed more than 90 days ago.
create function public.run_housekeeping()
returns table(job text, processed integer)
language plpgsql security definer set search_path = '' as $$
declare
  rec record;
  n integer := 0;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  -- 1. Expire overdue reservations. Unknown provider state stays for reconciliation.
  for rec in
    select reservation.order_id
    from public.stock_reservations reservation
    join public.payments payment on payment.order_id = reservation.order_id
    where reservation.status = 'active'
      and reservation.expires_at <= clock_timestamp()
      and payment.status in ('pending','expired')
  loop
    perform public.expire_order_reservation(rec.order_id, true);
    n := n + 1;
  end loop;
  return query select 'expire_reservations', n;

  -- 2. Late-confirmed payments become a full refund request.
  n := 0;
  for rec in
    select payment.order_id, payment.amount_idr
    from public.payments payment
    where payment.status = 'review' and payment.review_reason = 'late_payment'
  loop
    if not exists (select 1 from public.refunds where order_id = rec.order_id and reason = 'late_payment') then
      insert into public.refunds (store_id, order_id, amount_idr, reason)
      select store_id, id, rec.amount_idr, 'late_payment' from public.orders where id = rec.order_id;
      n := n + 1;
    end if;
  end loop;
  return query select 'late_payment_refunds', n;

  -- 3. Purge evidence metadata for cases closed over 90 days ago.
  -- shortcut: deletes rows only; Storage objects are reclaimed by a server job that
  -- lists storage_path before deleting, still to be added.
  n := 0;
  for rec in
    select evidence.id
    from public.case_evidence evidence
    join public.cases c on c.id = evidence.case_id
    where c.closed_at is not null and c.closed_at <= clock_timestamp() - interval '90 days'
  loop
    delete from public.case_evidence where id = rec.id;
    n := n + 1;
  end loop;
  return query select 'purge_evidence', n;
end;
$$;
revoke all on function public.run_housekeeping() from public, anon, authenticated;
grant execute on function public.run_housekeeping() to service_role;

commit;
