# Milestone 4/5: akses pesanan tamu

Tanggal: 2026-12-15

## Cakupan

Halaman status pesanan untuk tamu lewat tautan privat. Token order adalah bearer credential; hanya hash SHA-256 yang disimpan. Alamat, WhatsApp, dan hash token tidak pernah dikembalikan.

## Perubahan

- `supabase/migrations/20261210001000_guest_order_lookup.sql`: fungsi `lookup_order_by_token(bytea)` server-only yang mengembalikan DTO tersanitasi (nomor publik, status, total, item, status pembayaran, pengiriman).
- `src/app/api/order/route.ts`: menghash token dan memanggil RPC.
- `src/app/pesanan/[token]/page.tsx`: halaman status tamu.
- `supabase/tests/guest_order_lookup.sql`: tes RPC dan penolakan akses anonim.
- `supabase/tests/run-integration.py`: verifikasi token → DTO, tanpa kebocoran PII, dan 404 untuk token salah.

## Verifikasi

`run-local.py` (10 migration, 7 tes SQL), `run-integration.py`, lint, typecheck, dan build lulus.

## Batas

- Checkout belum memanggil `create_order_reservation` dari browser; tidak ada halaman checkout. Order hanya bisa dibuat lewat RPC server untuk pengujian saat ini.
- Halaman tamu belum menampilkan pembatalan atau pengajuan komplain; fitur tersebut butuh UI dan route lanjutan.
