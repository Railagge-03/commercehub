export default function HomePage() {
  return (
    <main>
      <p>CommerceHub</p>
      <h1>Toko tanaman hias.</h1>
      <p>
        Katalog tanaman indoor, outdoor, hias daun, dan gantung. Harga dan
        pembayaran aktif setelah data produk final.
      </p>
      <p>
        <a href="/katalog">Lihat katalog</a>
      </p>
      <section aria-labelledby="status-title">
        <h2 id="status-title">Status</h2>
        <dl>
          <div>
            <dt>Toko</dt>
            <dd>Surabaya</dd>
          </div>
          <div>
            <dt>Transaksi</dt>
            <dd>Uji internal</dd>
          </div>
        </dl>
      </section>
      <p className="note">Pratinjau. Harga jual belum ditetapkan.</p>
    </main>
  );
}
