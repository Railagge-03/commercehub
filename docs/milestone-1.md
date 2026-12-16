# Milestone 1: fondasi proyek

## Hasil

Next.js App Router, React, TypeScript strict, ESLint, Prettier, contoh environment, dan halaman status pengembangan tersedia. Halaman memakai HTML semantik dan font sistem untuk pratinjau teknis. Identitas visual toko belum ditentukan.

## File

- `package.json`, `package-lock.json`: dependency dan script.
- `tsconfig.json`, `eslint.config.mjs`, `.prettierignore`: pemeriksaan dan format.
- `.gitignore`, `.env.example`: konfigurasi lokal dan contoh nama environment.
- `src/app/layout.tsx`, `src/app/page.tsx`, `src/app/globals.css`: halaman awal.
- `README.md`: panduan pengembangan.

## Keputusan

Gunakan struktur App Router minimal. Modul bisnis, Supabase, dan komponen toko ditambahkan bersama milestone terkait agar fondasi tidak berisi abstraksi tanpa pemakai. Environment integrasi belum dikonsumsi aplikasi.

## Verifikasi

- `npm install`: berhasil, audit melaporkan nol vulnerability pada dependency yang terpasang.
- `npm run lint`: berhasil.
- `npm run typecheck`: berhasil.
- `npm run format:check`: seluruh file yang diperiksa sesuai format.
- `npm run build`: kompilasi berhasil; route `/` dan `/_not-found` dihasilkan statis.

Belum ada business logic untuk unit test. Pemeriksaan browser, responsivitas visual, dan interaksi belum dilakukan. Halaman status tidak memiliki kontrol interaktif.

## Temuan dan risiko

Installer memperingatkan ESLint 9.39.5 sudah di luar dukungan. Kompatibilitas upgrade tooling perlu ditinjau sebelum pemeliharaan lanjutan. Pemeriksaan di atas tidak membuktikan keamanan atau kesiapan transaksi produksi.

## Berikutnya

Finalisasi kontrak schema, status transaksi, dan RLS sebelum Milestone 2. Konfigurasi layanan, pajak, provider ongkir, dan data kemasan masih memerlukan verifikasi sesuai blueprint.
