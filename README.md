# CommerceHub

Toko tanaman hias Next.js App Router dengan TypeScript strict, Supabase (Postgres, Auth, Storage). Spesifikasi ada di [blueprint](docs/commercehub-blueprint.md).

## Menjalankan lokal

Gunakan Node.js 22 LTS atau lebih baru.

```sh
npm ci
cp .env.example .env.local   # isi NEXT_PUBLIC_SUPABASE_*, SUPABASE_SERVICE_ROLE_KEY
npm run dev
```

Buka http://localhost:3000. Halaman publik: `/`, `/katalog`, `/produk/[slug]`, `/pesanan/[token]`. Admin: `/login` lalu `/admin`.

## Pemeriksaan

```sh
npm run lint
npm run typecheck
npm run format:check
npm run build
```

## Tes database & integrasi

```sh
python3 supabase/tests/run-local.py      # PostgreSQL 16 disposable, migration + tes SQL
python3 supabase/tests/run-integration.py # stack Supabase lokal + aplikasi + Auth/REST/Storage
```

Keduanya memerlukan Docker dan (untuk integrasi) Supabase CLI. Tidak menyentuh project remote.

## Struktur

- `src/app`: halaman publik, admin, dan route API.
- `src/lib`: klien Supabase, katalog, adapter ongkir.
- `supabase/migrations`: schema, RLS, RPC.
- `docs`: blueprint dan laporan per milestone.

Secret service role, pembayaran, dan logistik hanya dibaca server. `.env*` tidak masuk git.

## Status

Database, RLS, Auth admin, katalog, checkout (ongkir placeholder), order tamu, pengiriman/komplain/refund, dan media sudah ada dan diuji lokal. Midtrans dan API ongkir asli belum terhubung (butuh kredensial sandbox). Lihat `docs/` untuk detail dan batas.
