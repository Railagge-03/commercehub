import CheckoutForm from "./checkout-form";

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export default async function CheckoutPage({
  searchParams,
}: {
  searchParams: Promise<{ item?: string }>;
}) {
  const { item } = await searchParams;
  if (!item || !uuid.test(item)) {
    return (
      <main>
        <h1>Checkout</h1>
        <p>Pilih produk terlebih dahulu.</p>
      </main>
    );
  }
  return (
    <main>
      <h1>Checkout</h1>
      <CheckoutForm itemId={item} />
    </main>
  );
}
