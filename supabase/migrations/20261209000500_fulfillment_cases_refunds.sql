begin;

create table public.shipments (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  order_id uuid not null unique,
  carrier text not null check (carrier in ('jne','jnt')),
  tracking_number text not null check (length(btrim(tracking_number)) > 0),
  estimated_delivery_date date not null,
  shipped_at timestamptz not null,
  carrier_delivered_at timestamptz,
  delivered_published_at timestamptz,
  updated_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key(store_id,order_id) references public.orders(store_id,id),
  check ((carrier_delivered_at is null) = (delivered_published_at is null)),
  check (carrier_delivered_at >= shipped_at)
);

create table public.cases (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  order_id uuid not null,
  type text not null check (type in ('damage_or_dead','wrong_item','missing_item','late_delivery','not_received','lost_package')),
  status text not null default 'open' check (status in ('open','under_review','awaiting_customer','awaiting_return','awaiting_replacement','resolved','closed')),
  resolution text check (resolution in ('refund','replacement','no_action')),
  first_response_due_at timestamptz not null,
  first_responded_at timestamptz,
  return_due_at timestamptz,
  return_received_at timestamptz,
  return_inspected_at timestamptz,
  replacement_wait_started_at timestamptz,
  replacement_due_at timestamptz,
  closed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(store_id,id),
  unique(store_id,order_id,id),
  foreign key(store_id,order_id) references public.orders(store_id,id),
  check ((status in ('closed','resolved')) = (closed_at is not null)),
  check (return_inspected_at >= return_received_at),
  check (replacement_due_at = replacement_wait_started_at + interval '7 days')
);
create unique index cases_one_active on public.cases(order_id)
where status not in ('closed','resolved');

create table public.case_messages (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  case_id uuid not null,
  author_type text not null check (author_type in ('customer','staff','system')),
  author_user_id uuid references auth.users(id),
  body text not null check (length(btrim(body)) between 1 and 10000),
  created_at timestamptz not null default now(),
  unique(store_id,case_id,id),
  foreign key(store_id,case_id) references public.cases(store_id,id),
  check ((author_type = 'staff') = (author_user_id is not null))
);

create table public.case_evidence (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  case_id uuid not null,
  message_id uuid,
  storage_path text not null unique,
  media_kind text not null check (media_kind in ('photo','unboxing_video')),
  mime_type text not null check (mime_type in ('image/jpeg','image/png','image/webp','video/mp4','video/webm')),
  size_bytes bigint not null check (size_bytes > 0),
  created_at timestamptz not null default now(),
  foreign key(store_id,case_id) references public.cases(store_id,id),
  foreign key(store_id,case_id,message_id) references public.case_messages(store_id,case_id,id)
);

create table public.refunds (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null,
  order_id uuid not null,
  case_id uuid,
  amount_idr bigint not null check (amount_idr > 0),
  reason text not null check (reason in ('cancellation','complaint','late_payment','lost_shipment')),
  status text not null default 'requested' check (status in ('requested','approved','processing','succeeded','failed','rejected')),
  method text,
  reference text,
  evidence_path text,
  approved_by uuid references auth.users(id),
  approved_at timestamptz,
  deadline_at timestamptz,
  succeeded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key(store_id,order_id) references public.orders(store_id,id),
  foreign key(store_id,order_id,case_id) references public.cases(store_id,order_id,id),
  check (status <> 'succeeded' or (succeeded_at is not null and length(btrim(reference)) > 0 and reference is not null))
);

create function private.limit_refund_total()
returns trigger language plpgsql set search_path = '' as $$
declare paid public.payments%rowtype; allocated bigint;
begin
  if tg_op = 'UPDATE' and (new.order_id <> old.order_id or new.store_id <> old.store_id) then
    raise exception 'Refund ownership is immutable' using errcode='23514';
  end if;
  select * into paid from public.payments where order_id = new.order_id for update;
  if not found or not (paid.status = 'paid' or paid.review_reason = 'late_payment') then
    raise exception 'Payment receipt has not been verified' using errcode='23514';
  end if;
  if tg_op = 'UPDATE' and old.status = 'succeeded' then
    raise exception 'Completed refund is immutable' using errcode='23514';
  end if;
  if new.status in ('requested','approved','processing','succeeded') then
    select coalesce(sum(amount_idr),0) into allocated from public.refunds
    where order_id=new.order_id and id<>new.id and status in ('requested','approved','processing','succeeded');
    if allocated + new.amount_idr > paid.amount_idr then
      raise exception 'Refund exceeds received payment' using errcode='23514';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function private.limit_refund_total() from public,anon,authenticated;
create trigger refunds_limit before insert or update on public.refunds
for each row execute function private.limit_refund_total();

do $$
declare t text;
begin
  foreach t in array array['shipments','cases','case_messages','case_evidence','refunds'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('revoke all on public.%I from public,anon,authenticated,service_role',t);
    execute format('grant select on public.%I to authenticated',t);
    execute format('grant select,insert,update on public.%I to service_role',t);
    execute format('create policy %I on public.%I for select to authenticated using (private.is_active_staff(store_id))',t||'_staff_read',t);
  end loop;
  foreach t in array array['shipments','cases','refunds'] loop
    execute format('create trigger %I before update on public.%I for each row execute function private.touch_updated_at()',t||'_touch',t);
  end loop;
end;
$$;
create index cases_store_status on public.cases(store_id,status,created_at);
create index case_messages_thread on public.case_messages(case_id,created_at);
create index refunds_store_status on public.refunds(store_id,status,deadline_at);
commit;
