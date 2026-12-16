"use client";

import { use, useEffect, useState } from "react";

type Order = {
  public_number: string;
  status: string;
  total_idr: number;
  subtotal_idr: number;
  shipping_idr: number;
  created_at: string;
  paid_at: string | null;
  payment_status: string | null;
  shipment: {
    carrier: string;
    tracking_number: string;
    delivered_at: string | null;
  } | null;
  items: {
    name: string;
    sku: string;
    quantity: number;
    unit_price_idr: number;
  }[];
};

const labels: Record<string, string> = {
  pending_payment: "Menunggu pembayaran",
  paid: "Dibayar",
  processing: "Diproses",
  shipped: "Dikirim",
  delivered: "Terkirim",
  cancelled: "Dibatalkan",
};

export default function OrderStatusPage({
  params,
}: {
  params: Promise<{ token: string }>;
}) {
  const { token } = use(params);
  const [order, setOrder] = useState<Order | null>(null);
  const [state, setState] = useState<"loading" | "found" | "missing">(
    "loading",
  );

  useEffect(() => {
    let active = true;
    fetch(`/api/order?token=${encodeURIComponent(token)}`, {
      cache: "no-store",
    })
      .then(async (response) => {
        if (!active) return;
        if (response.status === 404) {
          setState("missing");
          return;
        }
        const data = (await response.json()) as Order;
        setOrder(data);
        setState("found");
      })
      .catch(() => active && setState("missing"));
    return () => {
      active = false;
    };
  }, [token]);

  if (state === "loading")
    return <main aria-busy="true">Memuat pesanan...</main>;
  if (state === "missing" || !order)
    return (
      <main>Pesanan tidak ditemukan. Periksa tautan dari konfirmasi Anda.</main>
    );

  return (
    <main>
      <h1>Pesanan {order.public_number}</h1>
      <p>Status: {labels[order.status] ?? order.status}</p>
      <dl>
        <div>
          <dt>Total</dt>
          <dd>Rp{order.total_idr}</dd>
        </div>
        <div>
          <dt>Ongkir</dt>
          <dd>Rp{order.shipping_idr}</dd>
        </div>
      </dl>
      <ul>
        {order.items.map((item) => (
          <li key={item.sku}>
            {item.name} &times; {item.quantity} &middot; Rp{item.unit_price_idr}
          </li>
        ))}
      </ul>
      {order.shipment ? (
        <section aria-label="Pengiriman">
          <h2>Pengiriman</h2>
          <p>
            {order.shipment.carrier.toUpperCase()} &middot;{" "}
            {order.shipment.tracking_number}
          </p>
        </section>
      ) : null}
    </main>
  );
}
