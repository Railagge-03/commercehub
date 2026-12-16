import type { MetadataRoute } from "next";
import { getCatalog } from "@/lib/catalog";

export const dynamic = "force-dynamic";

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const base = (
    process.env.NEXT_PUBLIC_SITE_URL ?? "http://localhost:3000"
  ).replace(/\/$/, "");
  const products = await getCatalog();
  return [
    { url: `${base}/katalog`, changeFrequency: "weekly" },
    ...products.map((p) => ({ url: `${base}/produk/${p.slug}` })),
  ];
}
