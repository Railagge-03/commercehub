# Checkout tamu

Tanggal: 2026-12-16

## Alur

1. `GET /checkout?item=<inventoryItemId>` menampilkan form.
2. Form mem-POST ke `/api/checkout` dengan nama, WhatsApp, alamat, kurir.
3. Server menurunkan store dari inventory item (tidak dipercaya dari browser), membuat quote ongkir sementara, memanggil `create_order_reservation`, lalu mengembalikan token mentah sekali.
4. Browser diarahkan ke `/pesanan/<token>`.

## Ongkir

`src/lib/shipping/quote.ts` adalah adapter placeholder: tarif tetap Rp20.000 dengan `source: "placeholder"`. Bukan tarif resmi JNE/J&T. Halaman dan respons menandainya sebagai estimasi sementara.

## Keamanan

- Store diambil dari database, bukan dari body.
- Idempotency key wajib 16-200 karakter; permintaan ganda dengan isi berbeda ditolak 409.
- Token order acak 32 byte; hanya hash SHA-256 disimpan.
- Nominal dihitung server dari harga varian di database.

## Verifikasi

`run-integration.py`: input tidak valid 400, checkout valid 201 dengan quote placeholder berlabel, order tampil di halaman tamu sebagai `pending_payment`, checkout kedua untuk stok terakhir 409.

## Batas

- Halaman katalog belum ada; `item` berasal dari tautan produk yang belum dibuat.
- Pembayaran Midtrans belum terhubung; order tetap `pending_payment` sampai webhook nyata.
- Ongkir masih placeholder; ganti adapter sebelum checkout produksi.
