import { createClient } from "@/lib/supabase/server";

export const runtime = "nodejs";

const headers = { "Cache-Control": "no-store" };
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function num(value: unknown, min: number): number | null {
  const n = Number(value);
  return Number.isInteger(n) && n >= min ? n : null;
}

export async function POST(request: Request) {
  // Bearer token from fetch callers, otherwise the cookie session from the admin UI.
  const bearer = /^Bearer (.+)$/.exec(
    request.headers.get("authorization") ?? "",
  )?.[1];
  let storeId: string | null = null;

  if (bearer) {
    const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
    const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
    const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
    if (!url || !anon || !serviceKey)
      return Response.json(
        { error: "Layanan belum dikonfigurasi." },
        { status: 503, headers },
      );
    const base = url.replace(/\/$/, "");
    const whoami = await fetch(`${base}/auth/v1/user`, {
      headers: { apikey: anon, Authorization: `Bearer ${bearer}` },
      cache: "no-store",
      signal: AbortSignal.timeout(15_000),
    });
    if (!whoami.ok)
      return Response.json({ error: "Belum masuk." }, { status: 401, headers });
    const user = (await whoami.json()) as { id?: string };
    const profileRes = await fetch(
      `${base}/rest/v1/staff_profiles?user_id=eq.${user.id}&status=eq.active&select=store_id`,
      {
        headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
        cache: "no-store",
        signal: AbortSignal.timeout(15_000),
      },
    );
    const profiles = (await profileRes.json()) as { store_id: string }[];
    if (!user.id || profiles.length !== 1)
      return Response.json(
        { error: "Bukan staf aktif." },
        { status: 403, headers },
      );
    storeId = profiles[0].store_id;
  } else {
    const supabase = await createClient();
    const {
      data: { user },
    } = await supabase.auth.getUser();
    if (!user)
      return Response.json({ error: "Belum masuk." }, { status: 401, headers });
    const { data: profile } = await supabase
      .from("staff_profiles")
      .select("store_id")
      .eq("user_id", user.id)
      .eq("status", "active")
      .single();
    if (!profile)
      return Response.json(
        { error: "Bukan staf aktif." },
        { status: 403, headers },
      );
    storeId = profile.store_id;
  }

  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return Response.json(
      { error: "Body tidak valid." },
      { status: 400, headers },
    );
  }

  const productId = typeof body.productId === "string" ? body.productId : "";
  const sku = typeof body.sku === "string" ? body.sku.trim() : "";
  const name = typeof body.name === "string" ? body.name.trim() : "";
  const potColor =
    typeof body.potColor === "string" ? body.potColor.trim() : "";
  const price = num(body.priceIdr, 0);
  const weight = num(body.weightG, 1);
  const length = num(body.lengthMm, 1);
  const width = num(body.widthMm, 1);
  const height = num(body.heightMm, 1);
  const onHand = num(body.onHand, 0);

  if (
    !uuid.test(productId) ||
    !sku ||
    !name ||
    !potColor ||
    price === null ||
    weight === null ||
    length === null ||
    width === null ||
    height === null ||
    onHand === null
  ) {
    return Response.json(
      { error: "Data varian tidak valid." },
      { status: 400, headers },
    );
  }

  // Confirm the product belongs to the caller's store before creating anything.
  const checkBase = process.env.NEXT_PUBLIC_SUPABASE_URL!.replace(/\/$/, "");
  const checkKey = process.env.SUPABASE_SERVICE_ROLE_KEY!;
  const productRes = await fetch(
    `${checkBase}/rest/v1/products?id=eq.${productId}&store_id=eq.${storeId}&select=id`,
    {
      headers: { apikey: checkKey, Authorization: `Bearer ${checkKey}` },
      cache: "no-store",
      signal: AbortSignal.timeout(15_000),
    },
  );
  const products = (await productRes.json()) as { id: string }[];
  if (products.length !== 1)
    return Response.json(
      { error: "Produk tidak ditemukan." },
      { status: 404, headers },
    );

  const serviceUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!serviceUrl || !serviceKey)
    return Response.json(
      { error: "Layanan belum dikonfigurasi." },
      { status: 503, headers },
    );

  const response = await fetch(
    `${serviceUrl.replace(/\/$/, "")}/rest/v1/rpc/admin_create_variant`,
    {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        p_product_id: productId,
        p_sku: sku,
        p_name: name,
        p_pot_color: potColor,
        p_price_idr: price,
        p_package_weight_g: weight,
        p_package_length_mm: length,
        p_package_width_mm: width,
        p_package_height_mm: height,
        p_on_hand: onHand,
      }),
      cache: "no-store",
      signal: AbortSignal.timeout(30_000),
    },
  );

  if (!response.ok) {
    const message = await response.text();
    if (message.includes("duplicate key"))
      return Response.json(
        { error: "SKU sudah dipakai." },
        { status: 409, headers },
      );
    if (message.includes("variant_pack"))
      return Response.json(
        { error: "Produk ini bukan tipe varian." },
        { status: 409, headers },
      );
    return Response.json(
      { error: "Varian gagal dibuat." },
      { status: 400, headers },
    );
  }
  const variantId = (await response.json()) as string;
  return Response.json({ variantId }, { status: 201, headers });
}
