import { createHash, randomBytes, randomUUID } from "node:crypto";
import { getPlaceholderQuote } from "@/lib/shipping/quote";

export const runtime = "nodejs";

const headers = {
  "Cache-Control": "no-store",
  "Referrer-Policy": "no-referrer",
};
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const whatsapp = /^\+[1-9][0-9]{7,14}$/;

function config() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) return null;
  return { url: url.replace(/\/$/, ""), key };
}

async function rpc<T>(
  cfg: { url: string; key: string },
  fn: string,
  args: unknown,
): Promise<T> {
  const response = await fetch(`${cfg.url}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: {
      apikey: cfg.key,
      Authorization: `Bearer ${cfg.key}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(args),
    cache: "no-store",
    signal: AbortSignal.timeout(30_000),
  });
  if (!response.ok) throw new Error(await response.text());
  return response.json() as Promise<T>;
}

type Body = {
  inventoryItemId?: string;
  name?: string;
  whatsapp?: string;
  address?: Record<string, string>;
  provider?: string;
  idempotencyKey?: string;
};

export async function POST(request: Request) {
  const cfg = config();
  if (!cfg)
    return Response.json(
      { error: "Layanan belum dikonfigurasi." },
      { status: 503, headers },
    );

  let body: Body;
  try {
    body = (await request.json()) as Body;
  } catch {
    return Response.json(
      { error: "Body tidak valid." },
      { status: 400, headers },
    );
  }

  const name = (body.name ?? "").trim();
  const phone = (body.whatsapp ?? "").trim();
  const address = body.address;
  const itemId = body.inventoryItemId ?? "";
  const provider = body.provider === "jnt" ? "jnt" : "jne";
  const idempotencyKey = (body.idempotencyKey ?? "").trim();

  if (
    !uuid.test(itemId) ||
    name.length < 1 ||
    name.length > 120 ||
    !whatsapp.test(phone) ||
    !address ||
    typeof address !== "object" ||
    Object.values(address).some(
      (v) => typeof v !== "string" || v.length > 200,
    ) ||
    idempotencyKey.length < 16 ||
    idempotencyKey.length > 200
  ) {
    return Response.json(
      { error: "Data pesanan tidak valid." },
      { status: 400, headers },
    );
  }

  // Store is derived from the inventory item, never trusted from the browser.
  let storeId: string;
  try {
    const response = await fetch(
      `${cfg.url}/rest/v1/inventory_items?id=eq.${itemId}&active=eq.true&select=store_id`,
      {
        headers: { apikey: cfg.key, Authorization: `Bearer ${cfg.key}` },
        cache: "no-store",
        signal: AbortSignal.timeout(30_000),
      },
    );
    if (!response.ok) throw new Error("lookup failed");
    const items = (await response.json()) as { store_id: string }[];
    if (items.length !== 1)
      return Response.json(
        { error: "Produk tidak tersedia." },
        { status: 404, headers },
      );
    storeId = items[0].store_id;
  } catch {
    return Response.json(
      { error: "Produk tidak tersedia." },
      { status: 404, headers },
    );
  }

  const quote = getPlaceholderQuote(provider);
  const token = randomBytes(32).toString("base64url");
  const tokenHash = `\\x${createHash("sha256").update(token).digest("hex")}`;
  const publicNumber = `ORD-${randomUUID().slice(0, 8).toUpperCase()}`;

  try {
    const rows = await rpc<
      { order_id: string; payment_id: string; payment_deadline: string }[]
    >(cfg, "create_order_reservation", {
      p_store_id: storeId,
      p_inventory_item_id: itemId,
      p_customer_name: name,
      p_customer_whatsapp: phone,
      p_shipping_address: address,
      p_shipping_provider: quote.provider,
      p_shipping_service: quote.service,
      p_shipping_quote_id: `placeholder-${provider}`,
      p_shipping_quote_expires_at: new Date(
        Date.now() + 60 * 60 * 1000,
      ).toISOString(),
      p_shipping_quote_snapshot: {
        amount_idr: quote.amountIdr,
        source: quote.source,
      },
      p_tax_included_idr: 0,
      p_tax_rate_basis_points: null,
      p_tax_policy_version: null,
      p_idempotency_key: idempotencyKey,
      p_public_number: publicNumber,
      p_access_token_hash: tokenHash,
      p_payment_provider_order_id: publicNumber,
    });
    if (rows.length !== 1) throw new Error("order not created");
    // The raw token is returned once; only its hash is stored.
    return Response.json(
      {
        publicNumber,
        token,
        paymentDeadline: rows[0].payment_deadline,
        quote: { ...quote, note: "Tarif ongkir masih sementara." },
      },
      { status: 201, headers },
    );
  } catch (error) {
    const message = error instanceof Error ? error.message : "";
    if (message.includes("Out of stock"))
      return Response.json({ error: "Stok habis." }, { status: 409, headers });
    if (message.includes("unavailable"))
      return Response.json(
        { error: "Produk tidak tersedia." },
        { status: 404, headers },
      );
    if (message.includes("Idempotency key conflicts"))
      return Response.json(
        { error: "Permintaan ganda tidak cocok." },
        { status: 409, headers },
      );
    return Response.json(
      { error: "Pesanan gagal dibuat." },
      { status: 500, headers },
    );
  }
}
