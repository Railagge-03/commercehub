"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";

type Product = { id: string; name: string };

export default function VariantForm({ products }: { products: Product[] }) {
  const router = useRouter();
  const [message, setMessage] = useState<{
    kind: "ok" | "err";
    text: string;
  } | null>(null);
  const [loading, setLoading] = useState(false);

  async function onSubmit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setMessage(null);
    setLoading(true);
    const form = new FormData(event.currentTarget);
    const res = await fetch("/api/admin/variant", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        productId: form.get("productId"),
        sku: form.get("sku"),
        name: form.get("name"),
        potColor: form.get("potColor"),
        priceIdr: Number(form.get("priceIdr")),
        weightG: Number(form.get("weightG")),
        lengthMm: Number(form.get("lengthMm")),
        widthMm: Number(form.get("widthMm")),
        heightMm: Number(form.get("heightMm")),
        onHand: Number(form.get("onHand")),
      }),
    });
    setLoading(false);
    const data = await res.json();
    if (!res.ok) {
      setMessage({ kind: "err", text: data.error ?? "Gagal menyimpan." });
      return;
    }
    setMessage({ kind: "ok", text: "Varian dibuat." });
    event.currentTarget.reset();
    router.refresh();
  }

  if (products.length === 0) return <p>Belum ada produk bertipe varian.</p>;

  return (
    <form onSubmit={onSubmit}>
      <label>
        Produk
        <select name="productId" required>
          {products.map((p) => (
            <option key={p.id} value={p.id}>
              {p.name}
            </option>
          ))}
        </select>
      </label>
      <label>
        SKU
        <input name="sku" required maxLength={64} />
      </label>
      <label>
        Nama varian
        <input name="name" required maxLength={120} />
      </label>
      <label>
        Warna pot
        <input name="potColor" required maxLength={40} />
      </label>
      <label>
        Harga (Rp)
        <input
          name="priceIdr"
          type="number"
          min={0}
          required
          inputMode="numeric"
        />
      </label>
      <fieldset>
        <legend>Ukuran paket</legend>
        <label>
          Berat (g)
          <input name="weightG" type="number" min={1} required />
        </label>
        <label>
          Panjang (mm)
          <input name="lengthMm" type="number" min={1} required />
        </label>
        <label>
          Lebar (mm)
          <input name="widthMm" type="number" min={1} required />
        </label>
        <label>
          Tinggi (mm)
          <input name="heightMm" type="number" min={1} required />
        </label>
      </fieldset>
      <label>
        Stok
        <input
          name="onHand"
          type="number"
          min={0}
          required
          defaultValue={0}
          inputMode="numeric"
        />
      </label>
      {message ? (
        <p role={message.kind === "err" ? "alert" : "status"}>{message.text}</p>
      ) : null}
      <button type="submit" disabled={loading}>
        {loading ? "Menyimpan..." : "Simpan varian"}
      </button>
    </form>
  );
}
