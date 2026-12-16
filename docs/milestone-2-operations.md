# Milestone 2: operasi pengiriman, komplain, dan refund

Tanggal: 2026-12-15

## Cakupan

Menambahkan RPC operasional sisi server untuk pengiriman, kasus komplain, pesan, dan refund yang sebelumnya hanya berupa tabel dengan constraint. RPC ini memvalidasi transisi status dan menulis audit untuk aksi staf. Ditambah worker housekeeping untuk expiry reservasi, refund pembayaran terlambat, dan purging bukti kedaluwarsa.

## Perubahan

- `supabase/migrations/20261210000800_operations_rpc.sql`: RPC `create_shipment`, `record_shipment_delivery`, `open_case`, `reopen_case`, `add_case_message`, `transition_case`, `resolve_case`, `approve_refund`, `process_refund`, `complete_refund`. Menambah kolom `cases.reopened_at` dan `cases.reopen_reason`.
- `supabase/tests/operations_rpc.sql`: tes alur pengiriman, komplain, reopen, dan refund.
- `supabase/migrations/20261210000900_housekeeping.sql`: fungsi `run_housekeeping()` untuk expire reservasi lewat deadline, enqueue refund pembayaran terlambat, dan purge metadata bukti kasus yang ditutup lebih dari 90 hari.
- `supabase/tests/housekeeping.sql`: tes ketiga job dan idempotensinya.

## Perilaku yang diperiksa

- Order belum dibayar tidak dapat dikirim; pengiriman mengubah order menjadi `shipped`.
- Carrier selain JNE/J&T dan tanggal estimasi masa lalu ditolak.
- Satu order hanya satu pengiriman; duplikat ditolak terlepas dari status order.
- Pencatatan terkirim mengubah order menjadi `delivered`; waktu terima tidak boleh sebelum pengiriman.
- Satu kasus aktif per order; pesan hanya pada kasus terbuka; transisi dan penyelesaian kasus tervalidasi.
- Reopen membutuhkan alasan dan hanya pada kasus tertutup.
- Refund mengikuti requested → approved → processing → succeeded; selesai tanpa referensi transfer ditolak; refund selesai tidak dapat diubah.
- Audit terekam untuk pembuatan pengiriman dan kasus.

## Verifikasi

`python3 supabase/tests/run-local.py` lulus seluruh migration dan tes SQL. `run-integration.py`, lint, typecheck, dan build juga lulus.

## Batas

RPC di atas memvalidasi transisi, tetapi tidak mengimplementasikan tenggat otomatis (48 jam komplain, tiga hari kerja refund, tujuh hari penggantian) sebagai perubahan status; tenggat tersebut tetap advisory dan diputuskan manual. `run_housekeeping` menghapus metadata bukti kedaluwarsa, tetapi object Storage belum direklamasi oleh server job. Penjadwalan waktu bisnis Asia/Jakarta belum diimplementasikan. Midtrans dan ongkir tetap menunggu integrasi serta kredensial sandbox.
