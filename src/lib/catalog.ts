import { existsSync } from "node:fs";
import path from "node:path";

export type CatalogItem = {
  slug: string;
  name: string;
  scientific_name: string | null;
  category: string | null;
  care_light: string | null;
  care_watering: string | null;
  in_stock: boolean;
  inventory_item_id: string | null;
};

export type CatalogProduct = CatalogItem & {
  description: string;
  care_adaptation: string | null;
};

function config() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !key) return null;
  return { url: url.replace(/\/$/, ""), key };
}

async function rpc<T>(fn: string, args: Record<string, unknown>): Promise<T> {
  const cfg = config();
  if (!cfg) return [] as unknown as T;
  const response = await fetch(`${cfg.url}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: {
      apikey: cfg.key,
      Authorization: `Bearer ${cfg.key}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(args),
    cache: "no-store",
    signal: AbortSignal.timeout(15_000),
  });
  if (!response.ok) return [] as unknown as T;
  return response.json() as Promise<T>;
}

export async function getCatalog(): Promise<CatalogItem[]> {
  return rpc<CatalogItem[]>("public_catalog", {});
}

export async function getProduct(slug: string): Promise<CatalogProduct | null> {
  const rows = await rpc<CatalogProduct[]>("public_product", { p_slug: slug });
  return rows[0] ?? null;
}

// Photos live in public/foto-tanaman keyed by slug; missing photos render no image.
export function photoFor(slug: string): string | null {
  return existsSync(
    path.join(process.cwd(), "public", "foto-tanaman", `${slug}.jpeg`),
  )
    ? `/foto-tanaman/${slug}.jpeg`
    : null;
}
