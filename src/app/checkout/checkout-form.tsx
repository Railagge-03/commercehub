"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";

export default function CheckoutForm({ itemId }: { itemId: string }) {
  const router = useRouter();
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  async function onSubmit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError("");
    setLoading(true);
    const form = new FormData(event.currentTarget);
    const res = await fetch("/api/checkout", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        inventoryItemId: itemId,
        name: form.get("name"),
        whatsapp: form.get("whatsapp"),
        address: {
          street: String(form.get("street") ?? ""),
          city: String(form.get("city") ?? ""),
        },
        provider: form.get("provider"),
        idempotencyKey: crypto.randomUUID(),
      }),
    });
    setLoading(false);
    const data = await res.json();
    if (!res.ok) {
      setError(data.error ?? "Pesanan gagal dibuat.");
      return;
    }
    router.replace(`/pesanan/${data.token}`);
  }

  return (
    <form onSubmit={onSubmit}>
      <label>
        Nama
        <input name="name" required maxLength={120} autoComplete="name" />
      </label>
      <label>
        WhatsApp
        <input
          name="whatsapp"
          required
          inputMode="tel"
          placeholder="+628..."
          autoComplete="tel"
        />
      </label>
      <label>
        Alamat
        <input
          name="street"
          required
          maxLength={200}
          autoComplete="street-address"
        />
      </label>
      <label>
        Kota
        <input
          name="city"
          required
          maxLength={200}
          autoComplete="address-level2"
        />
      </label>
      <label>
        Kurir
        <select name="provider" defaultValue="jne">
          <option value="jne">JNE</option>
          <option value="jnt">J&T</option>
        </select>
      </label>
      {error ? <p role="alert">{error}</p> : null}
      <button type="submit" disabled={loading}>
        {loading ? "Memproses..." : "Buat pesanan"}
      </button>
      <p className="note">
        Ongkir masih berupa estimasi sementara, bukan tarif resmi.
      </p>
    </form>
  );
}
