"""Run migrations and transaction tests in an isolated PostgreSQL container."""

import concurrent.futures
import pathlib
import subprocess
import time
import uuid

ROOT = pathlib.Path(__file__).resolve().parents[2]
NAME = f"commercehub-test-{uuid.uuid4().hex[:10]}"


def sql(source):
    return subprocess.run(
        ["docker", "exec", "-i", "-e", "PGPASSWORD=disposable-local-test", NAME, "psql", "-h", "127.0.0.1", "-U", "postgres", "-v", "ON_ERROR_STOP=1", "-At"],
        input=source, text=True, capture_output=True,
    )


def require(source):
    result = sql(source)
    if result.returncode:
        raise RuntimeError(result.stderr)
    return result.stdout


try:
    subprocess.run(
        ["docker", "run", "--rm", "-d", "--name", NAME,
         "-e", "POSTGRES_PASSWORD=disposable-local-test", "postgres:16"],
        check=True, capture_output=True,
    )
    for attempt in range(60):
        if sql("select 1").returncode == 0:
            break
        time.sleep(0.25)
    else:
        raise RuntimeError("Local PostgreSQL did not become ready")
    require("""
      create role anon;
      create role authenticated;
      create role service_role bypassrls;
      create schema auth;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$
        select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
      create function auth.role() returns text language sql stable as $$
        select nullif(current_setting('request.jwt.claim.role',true),'') $$;
      grant usage on schema auth to authenticated, service_role;
      create schema storage;
      create table storage.buckets (
        id text primary key, name text not null, public boolean not null,
        file_size_limit bigint, allowed_mime_types text[]
      );
    """)
    for migration in sorted((ROOT / "supabase/migrations").glob("*.sql")):
        require(migration.read_text())
        print(f"PASS migration {migration.name}", flush=True)
    for test in sorted((ROOT / "supabase/tests").glob("*.sql")):
        require(test.read_text())
        print(f"PASS test {test.name}", flush=True)

    fixture = (ROOT / "supabase/tests/orders_reservations.sql").read_text()
    require(fixture.split("set local role service_role;", 1)[0] + "commit;")

    def checkout(key, token):
        return sql(f"""
          begin;
          set local role service_role;
          select set_config('request.jwt.claim.role','service_role',true);
          select * from public.create_order_reservation(
            'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
            'Test buyer','+628123456789','{{}}','jne','REG','quote',now()+interval '1 hour',
            '{{"amount_idr":10000}}',0,null,'test','concurrent-key-{key}',
            'concurrent-order-{key}',decode(repeat('{token}',32),'hex'),'provider-{key}');
          commit;
        """)

    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda args: checkout(*args), [(1, "01"), (2, "02")]))
    assert sum(result.returncode == 0 for result in results) == 1, [r.stderr for r in results]
    assert any("Out of stock" in result.stderr for result in results)
    assert require("select count(*) from public.stock_reservations where status='active';").strip() == "1"
    print("PASS concurrent checkout: exactly one reservation for last stock", flush=True)

    require("truncate public.case_evidence, public.case_messages, public.refunds, public.cases, public.shipments, public.payment_events, public.cancellation_requests, public.payments, public.stock_reservations, public.order_items, public.orders;")
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda _: checkout(3, "03"), range(2)))
    assert all(result.returncode == 0 for result in results), [r.stderr for r in results]
    assert require("select count(*) from public.orders;").strip() == "1"
    print("PASS concurrent idempotency: two requests create one order", flush=True)
    assert require("select count(*) > 0 from public.audit_logs where entity_type='orders';").strip() == "t"
    assert require("""select count(*) from public.audit_logs where
      coalesce(after_state,'{}') ?| array['customer_name','customer_whatsapp','shipping_address','access_token_hash']
      or coalesce(before_state,'{}') ?| array['customer_name','customer_whatsapp','shipping_address','access_token_hash'];""").strip() == "0"
    denied = sql("set role service_role; delete from public.audit_logs;")
    assert denied.returncode != 0 and 'permission denied' in denied.stderr
    print("PASS audit: transaction records present, no customer fields, service role cannot delete", flush=True)
    require("""
      begin;
      set local role service_role;
      select set_config('request.jwt.claim.role','service_role',true);
      select public.confirm_order_payment(id,'refund-fixture-tx','settlement') from public.payments;
      insert into public.refunds(store_id,order_id,amount_idr,reason)
      select store_id,id,total_idr,'cancellation' from public.orders;
      commit;
    """)
    excess = sql("""set role service_role;
      insert into public.refunds(store_id,order_id,amount_idr,reason)
      select store_id,id,1,'cancellation' from public.orders;""")
    assert excess.returncode != 0 and 'Refund exceeds received payment' in excess.stderr
    print("PASS refund: full payment allocatable; additional refund rejected", flush=True)

    require("update public.refunds set status='rejected';")

    def allocate_refund(_):
        return sql("""begin; set local statement_timeout='10s'; set local role service_role;
          insert into public.refunds(store_id,order_id,amount_idr,reason)
          select store_id,id,70000,'cancellation' from public.orders;
          commit;""")

    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(allocate_refund, range(2)))
    assert sum(r.returncode == 0 for r in results) == 1, [r.stderr for r in results]
    assert any('Refund exceeds received payment' in r.stderr for r in results)
    assert require("select sum(amount_idr) from public.refunds where status='requested';").strip() == '70000'
    print("PASS concurrent refunds: only one allocation fits received payment", flush=True)

    for overdue in (False, True):
        require("truncate public.case_evidence, public.case_messages, public.refunds, public.cases, public.shipments, public.payment_events, public.cancellation_requests, public.payments, public.stock_reservations, public.order_items, public.orders;")
        require("update public.inventory_items set on_hand=1;")
        fresh = checkout(4, "04")
        assert fresh.returncode == 0, fresh.stderr
        if overdue:
            require("""
              update public.orders set created_at=now()-interval '26 hours',payment_deadline=now()-interval '1 hour';
              update public.stock_reservations set reserved_at=now()-interval '25 hours',expires_at=now()-interval '1 hour';
            """)
        operations = [
            "select public.confirm_order_payment(id,'race-payment','settlement') from public.payments;",
            "select public.expire_order_reservation(id,true) from public.orders;",
        ]

        def transact(operation):
            return sql("begin; set local statement_timeout='10s'; set local role service_role; "
                       "select set_config('request.jwt.claim.role','service_role',true); "
                       + operation + " commit;")

        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(transact, operations))
        assert all(r.returncode == 0 for r in results), [r.stderr for r in results]
        state = require("""select o.status,p.status,coalesce(p.review_reason,''),r.status,i.on_hand
          from public.orders o join public.payments p on p.order_id=o.id
          join public.stock_reservations r on r.order_id=o.id
          join public.inventory_items i on i.id=r.inventory_item_id;""").strip()
        if overdue:
            assert state in (
                "cancelled|review|late_payment|expired|1",
                "pending_payment|review|late_payment|active|1",
            ), state
        else:
            assert state == "paid|paid||consumed|0", state
        print(f"PASS payment/expiry concurrency (overdue={overdue}): {state}", flush=True)
finally:
    subprocess.run(["docker", "rm", "-f", NAME], capture_output=True)
