"""Exercise real Auth, REST, Storage and app routes in an isolated local stack."""

import base64
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
import re
import uuid

uuid_re = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")

ROOT = Path(__file__).resolve().parents[2]
WORK = Path(tempfile.mkdtemp(prefix="commercehub-integration-", dir="/tmp/opencode"))
project = WORK.name
app = None
started = False


def cli(*args):
    result = subprocess.run(
        ["supabase", *args, "--workdir", str(WORK)],
        capture_output=True, text=True, timeout=300,
    )
    if result.returncode:
        raise RuntimeError(f"Supabase {args[0]} failed: {result.stderr}")
    return result.stdout


def db(source):
    result = subprocess.run(
        ["docker", "exec", "-i", f"supabase_db_{project}", "psql",
         "-U", "postgres", "-v", "ON_ERROR_STOP=1", "-At"],
        input=source, text=True, capture_output=True, timeout=30,
    )
    if result.returncode:
        raise RuntimeError(result.stderr)
    return result.stdout.strip()


def http(base, path, token=None, body=None, method=None, content_type=None):
    status, _, body = http_raw(base, path, token, body, method, content_type)
    return status, body


def http_raw(base, path, token=None, body=None, method=None, content_type=None):
    headers = {}
    if base == api:
        headers["apikey"] = config["ANON_KEY"]
    if token:
        headers["Authorization"] = "Bearer " + token
    if isinstance(body, dict):
        body = json.dumps(body).encode()
        content_type = "application/json"
    if content_type:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(base + path, data=body, headers=headers, method=method)
    opener = urllib.request.build_opener(NoRedirect())
    try:
        with opener.open(req, timeout=30) as response:
            raw = response.read()
            if "application/json" in response.headers.get("Content-Type", ""):
                raw = json.loads(raw)
            return response.status, response.headers, raw
    except urllib.error.HTTPError as error:
        return error.code, error.headers, None


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def check(condition, label):
    if not condition:
        raise AssertionError(label)
    print("PASS " + label, flush=True)


try:
    cli("init")
    shutil.copytree(ROOT / "supabase/migrations", WORK / "supabase/migrations")
    # Alternate ports avoid the developer's normal local Supabase stack.
    config_path = WORK / "supabase/config.toml"
    config_path.write_text(config_path.read_text().replace("543", "553"))
    started = True
    cli("start", "--exclude", "studio,postgres-meta,edge-runtime,logflare,vector,supavisor,realtime,imgproxy")
    config = json.loads(cli("status", "-o", "json"))
    api = config["API_URL"]
    check(api.startswith("http://127.0.0.1:"), "stack is local")
    cli("migration", "up", "--local")
    for test in sorted((ROOT / "supabase/tests").glob("*.sql")):
        db(test.read_text())
        print("PASS real Supabase SQL " + test.name, flush=True)

    code, buckets = http(api, "/storage/v1/bucket", config["SERVICE_ROLE_KEY"])
    check(code == 200 and {"product-images", "case-evidence"} <= {b["id"] for b in buckets},
          "application buckets exist")

    email = f"{uuid.uuid4().hex}@example.com"
    password = secrets.token_urlsafe(24)
    code, user = http(api, "/auth/v1/admin/users", config["SERVICE_ROLE_KEY"],
                      {"email": email, "password": password, "email_confirm": True})
    check(code in (200, 201), "Auth user provisioning")
    uid = user["id"]
    code, session = http(api, "/auth/v1/token?grant_type=password", config["ANON_KEY"],
                         {"email": email, "password": password})
    check(code == 200, "Auth password login")
    jwt = session["access_token"]
    fixture = (ROOT / "supabase/tests/orders_reservations.sql").read_text()
    db(fixture.split("set local role service_role;", 1)[0] + "commit;")
    store = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
    code, rows = http(api, "/rest/v1/stores?select=id", jwt)
    check(code == 200 and rows == [], "user without staff profile has no store access")
    db(f"insert into public.staff_profiles(user_id,store_id,display_name,status) values ('{uid}','{store}','Fixture','active');")
    db("insert into public.stores(name,slug,origin_address) values ('Other fixture','other-fixture','{}');")
    code, rows = http(api, "/rest/v1/stores?select=id", jwt)
    check(code == 200 and rows == [{"id": store}], "JWT staff sees only assigned store")

    token = secrets.token_urlsafe(32)
    token_hash = hashlib.sha256(token.encode()).hexdigest()
    db(f"""begin; set local role service_role;
      select set_config('request.jwt.claim.role','service_role',true);
      select * from public.create_order_reservation(
        '{store}','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','Fixture buyer','+628123456789',
        '{{}}','jne','REG','quote',now()+interval '1 hour','{{"amount_idr":10000}}',0,null,'test',
        'integration-order-key','integration-order',decode('{token_hash}','hex'),'integration-provider');
      insert into public.cases(store_id,order_id,type,first_response_due_at)
      select store_id,id,'wrong_item',now()+interval '24 hours' from public.orders;
      commit;""")
    case = db("select id from public.cases;")

    # Separate inventory item so checkout tests don't collide with the evidence fixture.
    db(f"""begin; set local role service_role;
      insert into public.sku_registry(store_id,sku) values ('{store}','CHECKOUT');
      insert into public.product_variants(store_id,product_id,sku_id,name,pot_color,price_idr,package_weight_g,package_length_mm,package_width_mm,package_height_mm)
      select '{store}', product_id, (select id from public.sku_registry where sku='CHECKOUT'), 'Checkout size', 'black', 50000, 900, 200, 200, 400
      from public.product_variants where store_id='{store}' limit 1;
      insert into public.inventory_items(store_id,product_id,variant_id,on_hand)
      select '{store}', product_id, id, 1 from public.product_variants where sku_id=(select id from public.sku_registry where sku='CHECKOUT');
      commit;""")
    checkout_item = db("select inventory_items.id from public.inventory_items join public.product_variants v on v.id=inventory_items.variant_id where v.sku_id=(select id from public.sku_registry where sku='CHECKOUT');")

    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    origin = f"http://127.0.0.1:{port}"
    env = {**os.environ, "NEXT_PUBLIC_SUPABASE_URL": api,
           "NEXT_PUBLIC_SUPABASE_ANON_KEY": config["ANON_KEY"],
           "SUPABASE_SERVICE_ROLE_KEY": config["SERVICE_ROLE_KEY"],
           "NEXT_TELEMETRY_DISABLED": "1"}
    with (WORK / "app.log").open("w") as log:
        app = subprocess.Popen(["node", "node_modules/next/dist/bin/next", "dev", "--port", str(port)],
                               cwd=ROOT, env=env, stdout=log, stderr=log)
    for _ in range(120):
        if app.poll() is not None:
            raise RuntimeError(f"App exited; inspect {WORK / 'app.log'}")
        try:
            code, _ = http(origin, "/api/media")
            if code:
                break
        except urllib.error.URLError:
            time.sleep(0.25)
    else:
        raise RuntimeError("App did not start")

    code, order_dto = http(origin, f"/api/order?token={token}")
    check(code == 200 and order_dto["public_number"] == "integration-order", "guest token resolves order")
    check(all(k not in order_dto for k in ("customer_name", "customer_whatsapp", "shipping_address")),
          "guest DTO leaks no personal fields")
    code, _ = http(origin, "/api/order?token=definitely-not-a-real-token-0000000000000000")
    check(code == 404, "unknown guest token returns 404")

    code, catalog = http(api, "/rest/v1/rpc/public_catalog", config["ANON_KEY"], {})
    check(code == 200 and len(catalog) >= 35, "anon catalog lists seeded products")
    check(all("price" not in row for row in catalog), "catalog exposes no price")
    code, hdrs, _ = http_raw(origin, "/")
    check(code == 200 and hdrs.get("X-Content-Type-Options") == "nosniff", "security headers set")
    check((hdrs.get("X-Powered-By") or "") == "", "powered-by header removed")
    code, _, robots = http_raw(origin, "/robots.txt")
    check(code == 200 and b"/admin" in robots and b"Sitemap" in robots, "robots.txt disallows admin")
    code, _, sitemap = http_raw(origin, "/sitemap.xml")
    check(code == 200 and b"/produk/" in sitemap, "sitemap lists products")
    code, detail = http(api, "/rest/v1/rpc/public_product", config["ANON_KEY"], {"p_slug": "monstera-deliciosa"})
    check(code == 200 and detail and detail[0]["name"] == "Monstera Deliciosa", "product detail by slug")
    code, _, page = http_raw(origin, "/katalog")
    check(code == 200 and b"Katalog tanaman" in page, "catalog page renders")
    code, _, page = http_raw(origin, "/produk/monstera-deliciosa")
    check(code == 200 and b"Monstera Deliciosa" in page, "product page renders")

    seed = db("""begin; set local role service_role;
      insert into public.products(store_id,slug,name,sales_mode,publication_status)
      values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','admin-variant-test','Admin variant test','variant_pack','active')
      on conflict (store_id,slug) do update set name=excluded.name returning id;
      commit;""").strip().splitlines()
    seed = next((line for line in seed if uuid_re.match(line)), "")
    code, _ = http(origin, "/api/admin/variant", None, {"productId": seed}, "POST")
    check(code == 401, "variant creation needs staff login")
    code, made = http(origin, "/api/admin/variant", jwt, {
        "productId": seed, "sku": "ADM-M-1", "name": "Ukuran M", "potColor": "hitam",
        "priceIdr": 75000, "weightG": 1000, "lengthMm": 200, "widthMm": 200, "heightMm": 400,
        "onHand": 3}, "POST")
    check(code == 201 and made.get("variantId"), "staff creates variant with stock")
    if made and made.get("variantId"):
        check(db(f"select on_hand from public.inventory_items where variant_id='{made['variantId']}';").strip() == "3",
              "created variant has stock")


    code, _ = http(origin, "/api/checkout", None, {"inventoryItemId": "x"}, "POST")
    check(code == 400, "checkout rejects invalid input")
    code, checkout = http(origin, "/api/checkout", None, {
        "inventoryItemId": checkout_item, "name": "Buyer", "whatsapp": "+628123456789",
        "address": {"street": "Jl. Test 1", "city": "Surabaya"}, "provider": "jne",
        "idempotencyKey": "checkout-key-00001-abcdef"}, "POST")
    check(code == 201 and checkout.get("token") and checkout["quote"]["source"] == "placeholder",
          "checkout creates order with labelled placeholder quote")
    code, placed = http(origin, f"/api/order?token={checkout['token']}")
    check(code == 200 and placed["status"] == "pending_payment", "placed order visible to guest")
    code, _ = http(origin, "/api/checkout", None, {
        "inventoryItemId": checkout_item, "name": "Buyer", "whatsapp": "+628123456789",
        "address": {"street": "Jl. Test 1", "city": "Surabaya"}, "provider": "jne",
        "idempotencyKey": "checkout-key-00002-abcdef"}, "POST")
    check(code == 409, "second checkout for last stock rejected")

    png = base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a9ioAAAAASUVORK5CYII=")
    def upload(path, credential, data=png, mime="image/png"):
        return http(origin, path, credential, data, "POST", mime)

    evidence_path = f"/api/media?caseId={case}"
    code, _ = upload(evidence_path, None)
    check(code == 401, "unauthenticated evidence upload denied")
    code, _ = upload(evidence_path, "invalid-token-value-0000000000000000000000000")
    check(code == 404, "wrong order token denied")
    code, _ = upload(evidence_path, token, b"not a PNG")
    check(code == 415, "spoofed image content denied")
    oversized = subprocess.run(
        ["curl", "--silent", "--output", "/dev/null", "--write-out", "%{http_code}",
         "--config", "-"], input=f'url = "{origin}{evidence_path}"\nrequest = "POST"\n'
         f'header = "Authorization: Bearer {token}"\nheader = "Content-Type: image/png"\n'
         f'header = "Content-Length: {5 * 1024 * 1024 + 1}"\ndata = "x"\n',
        text=True, capture_output=True, timeout=30,
    )
    check(oversized.stdout == "413", "oversized photo denied before body transfer")
    code, evidence = upload(evidence_path, token)
    check(code == 201, "matching order token uploads private evidence")
    eid = evidence["id"]
    object_path = db(f"select storage_path from public.case_evidence where id='{eid}';")
    code, _ = http(api, "/storage/v1/object/public/case-evidence/" + object_path)
    check(code >= 400, "private evidence cannot be fetched publicly")
    code, _ = http(api, "/storage/v1/object/case-evidence/" + object_path, jwt, png, "POST", "image/png")
    check(code >= 400, "direct Storage write bypass denied")
    code, _ = http(origin, f"/api/media?id={eid}", "wrong-token-00000000000000000000000000000")
    check(code == 404, "wrong token cannot sign evidence")
    for credential, label in ((token, "order token"), (jwt, "active staff")):
        code, signed = http(origin, f"/api/media?id={eid}", credential)
        check(code == 200, label + " obtains signed URL")
        parsed = urllib.parse.urlsplit(signed["url"])
        code, downloaded = http(f"{parsed.scheme}://{parsed.netloc}", parsed.path + "?" + parsed.query)
        check(code == 200 and downloaded == png, label + " downloads original evidence")
    code, _ = upload(f"/api/media?storeId={store}", token)
    check(code == 404, "order token cannot upload product photo")
    code, product = upload(f"/api/media?storeId={store}", jwt)
    check(code == 201, "active staff uploads product photo")
    parsed = urllib.parse.urlsplit(product["url"])
    code, downloaded = http(f"{parsed.scheme}://{parsed.netloc}", parsed.path)
    check(code == 200 and downloaded == png, "product photo is publicly downloadable")
    code, _ = upload("/api/media?storeId=" + str(uuid.uuid4()), jwt)
    check(code == 404, "staff cannot upload into another store")
    db(f"update public.staff_profiles set status='suspended' where user_id='{uid}';")
    code, _ = http(origin, f"/api/media?id={eid}", jwt)
    check(code == 404, "suspended staff cannot sign private evidence")
    code, _ = upload(f"/api/media?storeId={store}", jwt)
    check(code == 404, "suspended staff cannot upload product photos")
    for _ in range(8):
        code, _ = upload(evidence_path, token)
        check(code == 201, "evidence below case limit accepted")
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda _: upload(evidence_path, token), range(2)))
    check(sorted(code for code, _ in results) == [201, 409], "concurrent uploads enforce ten-file limit")
    check(db(f"select count(*) from public.case_evidence where case_id='{case}';") == '10',
          "exactly ten evidence records remain")
    check(db(f"select count(*) from storage.objects where bucket_id='case-evidence' and name like '{store}/{case}/%';") == '10',
          "rejected upload object is cleaned up")
    principal_hash = hashlib.sha256(("order:" + db(f"select order_id from public.cases where id='{case}';")).encode()).hexdigest()
    db(f"update private.media_rate_limits set requests=30,window_started_at=now() where principal_hash='{principal_hash}';")
    code, _ = http(origin, f"/api/media?id={eid}", token)
    check(code == 429, "database-backed request limit enforced")
    code, _ = http(api, "/rest/v1/orders?select=id", config["ANON_KEY"])
    check(code in (401, 403), "anonymous REST order access denied")
    code, _ = http(api, "/storage/v1/bucket", config["SERVICE_ROLE_KEY"])
    check(code == 200, "Storage remains healthy")

    # Admin login: unauthenticated /admin redirects to /login, bad password rejected,
    # correct password lands on the dashboard.
    code, headers, _ = http_raw(origin, "/admin")
    check(code in (307, 308) and "login" in (headers.get("Location") or ""),
          "unauthenticated /admin redirects to login")
    code, headers, _ = http_raw(origin, "/login")
    check(code == 200, "login page renders")
    code, _ = http(api, "/auth/v1/token?grant_type=password", config["ANON_KEY"],
                   {"email": email, "password": "wrong-password"})
    check(code == 400, "wrong password rejected")
finally:
    if app is not None:
        app.terminate()
        try:
            app.wait(timeout=15)
        except subprocess.TimeoutExpired:
            app.kill()
            app.wait(timeout=10)
    if started:
        cli("stop", "--no-backup")
    print(f"Integration logs: {WORK / 'app.log'}", flush=True)
