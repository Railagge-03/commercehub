# Persiapan publish

Tanggal: 2026-12-16

## Siap

- **Build produksi** lulus (`npm run build`): route `/`, `/katalog`, `/produk/[slug]`, `/pesanan/[token]`, `/login`, `/admin`, `/admin/produk`, `/api/*`, `/robots.txt`, `/sitemap.xml`.
- **Security headers** di `next.config.ts`: nosniff, X-Frame-Options DENY, Referrer-Policy, Permissions-Policy, HSTS. `X-Powered-By` dihapus.
- **SEO**: `metadataBase` dari `NEXT_PUBLIC_SITE_URL`, title template, `robots.txt` (admin/login/checkout/pesanan/api disallow), `sitemap.xml` dari katalog.
- **Tes**: `run-local.py` 28 cek, `run-integration.py` 68 cek, lint/typecheck/build.

## Wajib sebelum go-live (butuh lu / kredensial)

1. **Env produksi**: `NEXT_PUBLIC_SITE_URL` (domain nyata), `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`. Service role hanya di server.
2. **Migrasi ke Supabase remote**: `supabase link` + `supabase db push`. Belum dijalankan; perlu persetujuan.
3. **Akun admin**: buat user Auth lalu seed `staff_profiles` aktif.
4. **Midtrans**: `MIDTRANS_SERVER_KEY` sandbox/produksi + adapter checkout/webhook (belum ada).
5. **Ongkir**: API JNE/J&T asli menggantikan adapter placeholder.
6. **Data**: harga jual disetujui (katalog saat ini menyembunyikan harga), stok via `/admin/produk`, sisa foto 25 produk.
7. **Hukum**: syarat layanan, privasi, kebijakan komplain/retur sebelum menerima pembayaran.

## Batas

Checkout berjalan end-to-end tanpa pembayaran nyata (order `pending_payment`). Tidak ada klaim kesiapan transaksi produksi sampai item 4-7 selesai.
