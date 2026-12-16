import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import VariantForm from "./variant-form";

export default async function AdminProductsPage() {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();
  if (!user) redirect("/login");

  const { data: profile } = await supabase
    .from("staff_profiles")
    .select("store_id, status")
    .eq("user_id", user.id)
    .eq("status", "active")
    .single();
  if (!profile) redirect("/admin");

  const { data: products } = await supabase
    .from("products")
    .select("id, name")
    .eq("store_id", profile.store_id)
    .eq("sales_mode", "variant_pack")
    .order("name");

  return (
    <main>
      <h1>Tambah varian &amp; stok</h1>
      <p>Varian baru langsung bisa dibeli jika stok lebih dari nol.</p>
      <VariantForm products={products ?? []} />
    </main>
  );
}
