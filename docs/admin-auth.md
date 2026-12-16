# Autentikasi dan dashboard admin

## Alur

- Login email/kata sandi lewat Supabase Auth, halaman `/login`.
- `src/proxy.ts` (pengganti `middleware.ts` pada Next.js 16) mengarahkan pengunjung `/admin` yang belum login ke `/login`, dan pengguna yang sudah login keluar dari `/login`.
- `/admin` memeriksa profil `staff_profiles` aktif; akun tanpa profil staf aktif ditolak.
- Akun dibuat operator tepercaya melalui Supabase Auth, tidak ada pendaftaran publik yang memberi hak staf.

## File

- `src/lib/supabase/server.ts`: client server cookie-based.
- `src/proxy.ts`: proteksi rute.
- `src/app/login/`: halaman dan form login.
- `src/app/admin/`: dashboard minimal (daftar pesanan) dan tombol keluar.

## Batas

- Dashboard hanya menampilkan daftar pesanan terbaru; operasi katalog, stok, kasus, dan refund belum memiliki UI.
- Halaman `/login` tanpa styling visual toko; identitas visual masih belum ditetapkan.
- `@supabase/ssr` dan `@supabase/supabase-js` ditambahkan sebagai dependency.
