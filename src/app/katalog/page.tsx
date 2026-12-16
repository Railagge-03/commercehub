import Link from "next/link";
import Image from "next/image";
import type { Metadata } from "next";
import { getCatalog, photoFor } from "@/lib/catalog";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
  title: "Katalog tanaman",
  description: "Daftar tanaman hias yang tersedia di toko.",
};

export default async function CatalogPage({
  searchParams,
}: {
  searchParams: Promise<{ q?: string; kategori?: string }>;
}) {
  const { q = "", kategori = "" } = await searchParams;
  const all = await getCatalog();
  const categories = Array.from(
    new Set(all.map((p) => p.category).filter(Boolean) as string[]),
  ).sort();
  const term = q.trim().toLowerCase();
  const items = all.filter(
    (p) =>
      (!term ||
        p.name.toLowerCase().includes(term) ||
        (p.scientific_name ?? "").toLowerCase().includes(term)) &&
      (!kategori || p.category === kategori),
  );

  return (
    <main>
      <h1>Katalog tanaman</h1>
      <form method="get" role="search">
        <input
          name="q"
          defaultValue={q}
          placeholder="Cari nama tanaman"
          aria-label="Cari nama tanaman"
        />
        {kategori ? (
          <input type="hidden" name="kategori" value={kategori} />
        ) : null}
        <button type="submit">Cari</button>
      </form>
      <nav aria-label="Filter kategori">
        <Link href="/katalog" aria-current={!kategori ? "true" : undefined}>
          Semua
        </Link>
        {categories.map((c) => (
          <Link
            key={c}
            href={`/katalog?kategori=${encodeURIComponent(c)}${term ? `&q=${encodeURIComponent(q)}` : ""}`}
            aria-current={kategori === c ? "true" : undefined}
          >
            {c}
          </Link>
        ))}
      </nav>
      {items.length === 0 ? (
        <p>Belum ada tanaman yang cocok. Coba kata kunci atau kategori lain.</p>
      ) : (
        <ul className="katalog">
          {items.map((p) => {
            const photo = photoFor(p.slug);
            return (
              <li key={p.slug}>
                <Link href={`/produk/${p.slug}`}>
                  {photo ? (
                    <span className="thumb">
                      <Image
                        src={photo}
                        alt={`Foto ${p.name}`}
                        fill
                        sizes="(max-width: 600px) 50vw, 220px"
                      />
                    </span>
                  ) : (
                    <span className="no-photo" aria-hidden="true" />
                  )}
                  <strong>{p.name}</strong>
                  {p.scientific_name ? <em>{p.scientific_name}</em> : null}
                </Link>
                <span
                  className={p.in_stock ? "status-tersedia" : "status-habis"}
                >
                  {p.in_stock ? "Tersedia" : "Belum tersedia"}
                </span>
              </li>
            );
          })}
        </ul>
      )}
    </main>
  );
}
