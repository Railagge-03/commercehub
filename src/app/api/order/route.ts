import { createHash } from "node:crypto";

export const runtime = "nodejs";

const headers = {
  "Cache-Control": "no-store",
  "Referrer-Policy": "no-referrer",
};

function config() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) return null;
  return { url: url.replace(/\/$/, ""), key };
}

function hashToken(token: string) {
  return `\\x${createHash("sha256").update(token).digest("hex")}`;
}

export async function GET(request: Request) {
  const cfg = config();
  if (!cfg)
    return Response.json(
      { error: "Layanan belum dikonfigurasi." },
      { status: 503, headers },
    );

  const token = new URL(request.url).searchParams.get("token");
  if (!token || token.length < 32 || token.length > 256) {
    return Response.json(null, { status: 404, headers });
  }

  const response = await fetch(`${cfg.url}/rest/v1/rpc/lookup_order_by_token`, {
    method: "POST",
    headers: {
      apikey: cfg.key,
      Authorization: `Bearer ${cfg.key}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ p_access_token_hash: hashToken(token) }),
    cache: "no-store",
    signal: AbortSignal.timeout(30_000),
  });

  if (!response.ok)
    return Response.json(
      { error: "Pesanan tidak ditemukan." },
      { status: 404, headers },
    );

  const order = await response.json();
  if (!order) return Response.json(null, { status: 404, headers });
  return Response.json(order, { headers });
}
