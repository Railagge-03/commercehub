import Link from "next/link";
import Image from "next/image";
import { notFound } from "next/navigation";
import { getProduct, photoFor } from "@/lib/catalog";

export const dynamic = "force-dynamic";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  const product = await getProduct(slug);
  return { title: product ? product.name : "Tanaman tidak ditemukan" };
}

export default async function ProductPage({
  params,
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  const product = await getProduct(slug);
  if (!product) notFound();
  const photo = photoFor(product.slug);

  return (
    <main>
      <p>
        <Link href="/katalog">Kembali ke katalog</Link>
      </p>
      <h1>{product.name}</h1>
      {product.scientific_name ? (
        <p>
          <em>{product.scientific_name}</em>
        </p>
      ) : null}
      {photo ? (
        <span className="detail-photo">
          <Image
            src={photo}
            alt={`Foto ${product.name}`}
            fill
            sizes="(max-width: 700px) 100vw, 512px"
            priority
          />
        </span>
      ) : null}
      {product.description ? <p>{product.description}</p> : null}
      <dl>
        {product.category ? (
          <div>
            <dt>Kategori</dt>
            <dd>{product.category}</dd>
          </div>
        ) : null}
        {product.care_light ? (
          <div>
            <dt>Cahaya</dt>
            <dd>{product.care_light}</dd>
          </div>
        ) : null}
        {product.care_watering ? (
          <div>
            <dt>Penyiraman</dt>
            <dd>{product.care_watering}</dd>
          </div>
        ) : null}
        {product.care_adaptation ? (
          <div>
            <dt>Adaptasi</dt>
            <dd>{product.care_adaptation}</dd>
          </div>
        ) : null}
        <div>
          <dt>Ketersediaan</dt>
          <dd>{product.in_stock ? "Tersedia" : "Belum tersedia"}</dd>
        </div>
      </dl>
      <p className="note">Harga dan stok final ditampilkan saat tersedia.</p>
      {product.in_stock && product.inventory_item_id ? (
        <p>
          <Link href={`/checkout?item=${product.inventory_item_id}`}>
            Beli tanaman ini
          </Link>
        </p>
      ) : (
        <p>
          <button type="button" disabled>
            Beli tanaman ini
          </button>
        </p>
      )}
    </main>
  );
}
