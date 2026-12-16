import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import SignOutButton from "./sign-out-button";

export default async function AdminPage() {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) redirect("/login");

  const { data: profile } = await supabase
    .from("staff_profiles")
    .select("display_name, status")
    .eq("user_id", user.id)
    .eq("status", "active")
    .single();

  if (!profile) {
    return (
      <main>
        <h1>Akses ditolak</h1>
        <p>Akun ini tidak memiliki profil staf aktif.</p>
      </main>
    );
  }

  const { data: orders } = await supabase
    .from("orders")
    .select("public_number, status, total_idr, created_at")
    .order("created_at", { ascending: false })
    .limit(20);

  return (
    <main>
      <h1>Dashboard admin</h1>
      <p>Masuk sebagai {profile.display_name}.</p>
      <p>
        <a href="/admin/produk">Tambah varian &amp; stok</a>
      </p>
      <section aria-labelledby="orders-title">
        <h2 id="orders-title">Pesanan terbaru</h2>
        {orders && orders.length > 0 ? (
          <ul>
            {orders.map((order) => (
              <li key={order.public_number}>
                {order.public_number} &middot; {order.status} &middot; Rp
                {order.total_idr}
              </li>
            ))}
          </ul>
        ) : (
          <p>Belum ada pesanan.</p>
        )}
      </section>
      <SignOutButton />
    </main>
  );
}
