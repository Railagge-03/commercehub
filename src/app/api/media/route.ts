import { createHash, randomUUID } from "node:crypto";

export const runtime = "nodejs";

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const imageLimit = 5 * 1024 * 1024;
const videoLimit = 25 * 1024 * 1024;
const headers = {
  "Cache-Control": "no-store",
  "Referrer-Policy": "no-referrer",
};

class HttpError extends Error {
  constructor(
    public status: number,
    message: string,
  ) {
    super(message);
  }
}

function config() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key)
    throw new HttpError(503, "Layanan media belum dikonfigurasi.");
  return { url: url.replace(/\/$/, ""), key };
}

async function backend(path: string, init: RequestInit = {}) {
  const { url, key } = config();
  return fetch(`${url}${path}`, {
    ...init,
    headers: { apikey: key, Authorization: `Bearer ${key}`, ...init.headers },
    cache: "no-store",
    signal: AbortSignal.timeout(30_000),
  });
}

async function json<T>(path: string, init: RequestInit = {}): Promise<T> {
  const response = await backend(path, init);
  if (!response.ok) throw new HttpError(502, "Layanan media tidak tersedia.");
  return response.json() as Promise<T>;
}

function digest(value: string) {
  return createHash("sha256").update(value).digest("hex");
}

function credential(request: Request) {
  const match = /^Bearer ([A-Za-z0-9_.-]{32,4096})$/.exec(
    request.headers.get("authorization") ?? "",
  );
  if (!match) throw new HttpError(401, "Otorisasi diperlukan.");
  return match[1];
}

async function authorize(token: string, storeId: string, orderId?: string) {
  let principal: string | undefined;
  if (token.includes(".")) {
    const response = await backend("/auth/v1/user", {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (response.ok) {
      const user = (await response.json()) as { id: string };
      if (uuid.test(user.id)) {
        const profiles = await json<{ user_id: string }[]>(
          `/rest/v1/staff_profiles?user_id=eq.${user.id}&store_id=eq.${storeId}&status=eq.active&select=user_id`,
        );
        const stores = await json<{ id: string }[]>(
          `/rest/v1/stores?id=eq.${storeId}&active=eq.true&select=id`,
        );
        if (profiles.length === 1 && stores.length === 1)
          principal = `staff:${user.id}`;
      }
    }
  } else if (orderId) {
    const orders = await json<{ id: string }[]>(
      `/rest/v1/orders?id=eq.${orderId}&store_id=eq.${storeId}&access_token_hash=eq.${encodeURIComponent(`\\x${digest(token)}`)}&select=id`,
    );
    if (orders.length === 1) principal = `order:${orderId}`;
  }
  if (!principal)
    throw new HttpError(
      404,
      "Media tidak ditemukan atau akses tidak tersedia.",
    );
  const allowed = await json<boolean>("/rest/v1/rpc/consume_media_request", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ p_principal_hash: digest(principal) }),
  });
  if (!allowed)
    throw new HttpError(
      429,
      "Terlalu banyak permintaan. Coba lagi dalam satu menit.",
    );
}

async function body(request: Request, limit: number) {
  const length = request.headers.get("content-length");
  if (length && (!/^\d+$/.test(length) || Number(length) > limit))
    throw new HttpError(413, "Berkas terlalu besar.");
  const reader = request.body?.getReader();
  if (!reader) throw new HttpError(400, "Berkas diperlukan.");
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > limit) {
        await reader.cancel();
        throw new HttpError(413, "Berkas terlalu besar.");
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  if (!size) throw new HttpError(400, "Berkas kosong.");
  return Buffer.concat(chunks);
}

function extension(bytes: Buffer, mime: string) {
  if (
    mime === "image/png" &&
    bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))
  )
    return "png";
  if (
    mime === "image/jpeg" &&
    bytes[0] === 255 &&
    bytes[1] === 216 &&
    bytes[2] === 255
  )
    return "jpg";
  if (
    mime === "image/webp" &&
    bytes.toString("ascii", 0, 4) === "RIFF" &&
    bytes.toString("ascii", 8, 12) === "WEBP"
  )
    return "webp";
  if (
    mime === "video/mp4" &&
    bytes.length >= 12 &&
    bytes.toString("ascii", 4, 8) === "ftyp"
  )
    return "mp4";
  if (
    mime === "video/webm" &&
    bytes.subarray(0, 4).equals(Buffer.from([26, 69, 223, 163]))
  )
    return "webm";
  throw new HttpError(415, "Format berkas tidak sesuai.");
}

function failure(error: unknown) {
  const known = error instanceof HttpError;
  return Response.json(
    { error: known ? error.message : "Layanan media tidak tersedia." },
    {
      status: known ? error.status : 502,
      headers,
    },
  );
}

export async function POST(request: Request) {
  try {
    const token = credential(request);
    const params = new URL(request.url).searchParams;
    const caseId = params.get("caseId");
    let storeId = params.get("storeId");
    if (
      (!caseId && !storeId) ||
      (caseId && storeId) ||
      !uuid.test(caseId ?? storeId ?? "")
    )
      throw new HttpError(400, "Tujuan upload tidak valid.");
    if (caseId) {
      const cases = await json<
        { store_id: string; order_id: string; status: string }[]
      >(`/rest/v1/cases?id=eq.${caseId}&select=store_id,order_id,status`);
      if (cases.length !== 1)
        throw new HttpError(404, "Kasus tidak ditemukan.");
      storeId = cases[0].store_id;
      await authorize(token, storeId, cases[0].order_id);
      if (["closed", "resolved"].includes(cases[0].status))
        throw new HttpError(409, "Kasus sudah ditutup.");
    } else {
      await authorize(token, storeId!);
    }
    const mime =
      request.headers.get("content-type")?.split(";")[0].trim() ?? "";
    const video = ["video/mp4", "video/webm"].includes(mime);
    if (
      (!caseId && video) ||
      ![
        "image/png",
        "image/jpeg",
        "image/webp",
        "video/mp4",
        "video/webm",
      ].includes(mime)
    )
      throw new HttpError(415, "Tipe berkas tidak didukung.");
    const bytes = await body(request, video ? videoLimit : imageLimit);
    const ext = extension(bytes, mime);
    const id = randomUUID();
    const path = `${storeId}/${caseId ? `${caseId}/` : ""}${id}.${ext}`;
    const bucket = caseId ? "case-evidence" : "product-images";
    const uploaded = await backend(`/storage/v1/object/${bucket}/${path}`, {
      method: "POST",
      headers: { "Content-Type": mime, "x-upsert": "false" },
      body: new Uint8Array(bytes),
    });
    if (!uploaded.ok) throw new HttpError(502, "Upload gagal.");
    if (caseId) {
      try {
        const saved = await backend("/rest/v1/case_evidence", {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Prefer: "return=representation",
          },
          body: JSON.stringify({
            id,
            store_id: storeId,
            case_id: caseId,
            storage_path: path,
            media_kind: video ? "unboxing_video" : "photo",
            mime_type: mime,
            size_bytes: bytes.length,
          }),
        });
        if (!saved.ok) {
          const problem = (await saved.json()) as { code?: string };
          if (problem.code === "23514")
            throw new HttpError(
              409,
              "Kasus ditutup atau batas 10 berkas telah tercapai.",
            );
          throw new HttpError(502, "Bukti tidak dapat disimpan.");
        }
      } catch (error) {
        await backend(`/storage/v1/object/${bucket}`, {
          method: "DELETE",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ prefixes: [path] }),
        });
        throw error;
      }
      return Response.json({ id }, { status: 201, headers });
    }
    return Response.json(
      {
        path,
        url: `${config().url}/storage/v1/object/public/${bucket}/${path}`,
      },
      { status: 201, headers },
    );
  } catch (error) {
    return failure(error);
  }
}

export async function GET(request: Request) {
  try {
    const token = credential(request);
    const id = new URL(request.url).searchParams.get("id") ?? "";
    if (!uuid.test(id)) throw new HttpError(400, "ID media tidak valid.");
    const rows = await json<
      { store_id: string; case_id: string; storage_path: string }[]
    >(
      `/rest/v1/case_evidence?id=eq.${id}&select=store_id,case_id,storage_path`,
    );
    if (rows.length !== 1) throw new HttpError(404, "Media tidak ditemukan.");
    const evidence = rows[0];
    const cases = await json<{ order_id: string }[]>(
      `/rest/v1/cases?id=eq.${evidence.case_id}&select=order_id`,
    );
    if (cases.length !== 1) throw new HttpError(404, "Kasus tidak ditemukan.");
    await authorize(token, evidence.store_id, cases[0].order_id);
    const path = evidence.storage_path
      .split("/")
      .map(encodeURIComponent)
      .join("/");
    const signed = await json<{ signedURL: string }>(
      `/storage/v1/object/sign/case-evidence/${path}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ expiresIn: 60 }),
      },
    );
    return Response.json(
      { url: `${config().url}/storage/v1${signed.signedURL}`, expiresIn: 60 },
      { headers },
    );
  } catch (error) {
    return failure(error);
  }
}
