# Database CommerceHub

Storage dan endpoint media kini tersedia. Lihat [kontrak media dan runner integrasi](../docs/media-storage.md). RPC operasional pengiriman/komplain/refund tersedia; lihat [laporan operasi](../docs/milestone-2-operations.md). Login dan dashboard admin tersedia; lihat [dokumen admin](../docs/admin-auth.md). Catatan blocker bucket pada laporan sebelumnya sudah digantikan implementasi migration keenam.

Catatan terbaru: [verifikasi Milestone 2, 10 Desember 2026](../docs/milestone-2-verification.md). Migration kelima sudah tersedia dan diuji lokal bersama constraint pengiriman/komplain/refund, akses per toko, refund bersamaan, serta konfirmasi pembayaran versus expiry. Catatan di bawah mencatat progres tahap sebelumnya.

Pengujian lanjutan pada stack Supabase lokal asli juga meluluskan kelima migration, empat tes SQL, login Auth, serta isolasi toko dan pencabutan akses staf melalui JWT/REST. Bucket aplikasi belum tersedia; integrasi Storage produk dan Midtrans masih terblokir. Rincian bukti dan batasan ada pada catatan verifikasi di atas.

Migration pertama membentuk toko dan staf, dengan RLS read-only untuk staf aktif pada toko terkait. User Auth biasa dan staf suspended tidak memiliki akses. Browser tidak dapat membuat atau meningkatkan hak staf.

Provisioning toko dan staf dilakukan operator tepercaya. Belum ada seed data produksi atau akun admin otomatis.

## Verifikasi lokal

Untuk menjalankan seluruh migration, tes regresi, dan dua skenario koneksi bersamaan dalam container PostgreSQL 16 disposable:

```sh
python3 supabase/tests/run-local.py
```

Runner membutuhkan Docker dan Python 3. Container dibuat dengan nama unik tanpa port host, menggunakan kredensial khusus tes, lalu dihapus saat selesai. Role dan fungsi identitas Supabase disimulasikan; ini bukan pengujian layanan Supabase lengkap.

Gunakan Supabase CLI dan Docker pada database lokal terpisah. Jalankan `supabase init` lalu `supabase start` dari root proyek. Periksa koneksi lokal melalui `supabase status` sebelum menjalankan migration. Jangan memakai URL database remote untuk tes ini.

```sh
supabase migration up --local
psql "$LOCAL_DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/store_staff.sql
```

`LOCAL_DATABASE_URL` harus menunjuk database lokal disposable. Tes memakai fixture di dalam transaksi dan melakukan rollback. Test runner menghentikan eksekusi jika satu assertion gagal.

Migration kedua menyediakan kategori, produk, registry SKU, varian, listing individual, media, inventori, dan riwayat penyesuaian stok. Tabel katalog dibatasi per toko melalui RLS. Mutasi stok langsung oleh akun staf ditolak; RPC stok akan ditambahkan bersama reservasi. Produk memiliki store dan sales mode tetap setelah dibuat.

Jalankan tes katalog pada database lokal yang sama setelah migration:

```sh
psql "$LOCAL_DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/catalog_inventory.sql
```

Kedua migration dan tes telah dijalankan pada PostgreSQL 16 disposable dengan role Supabase serta `auth.uid()` disimulasikan. Constraint katalog, isolasi toko, pembatasan staf, dan penolakan mutasi stok langsung lulus. Ini belum merupakan pengujian integrasi Supabase lengkap atau uji konkurensi.

Endpoint katalog publik, checkout, RPC stok, autentikasi UI, dan akses pesanan tamu mengikuti schema di `docs/milestone-2-schema.md`. Belum ada migration yang diterapkan ke project remote.

## Draft order dan reservasi

`20261209000300_orders_reservations.sql` menambahkan order snapshot, payment, event pembayaran, pengajuan pembatalan, reservasi, dan fungsi transaksi database. Status masih dalam verifikasi lokal. Jangan terapkan migration ini ke production sebelum pengujian transaksi bersamaan, expiry, dan integrasi provider selesai.

`create_order_reservation` hanya dapat dipanggil server dengan service role. Server wajib memverifikasi alamat, quote provider, rincian pajak, dan token sebelum memanggilnya. Fungsi tidak menghubungi Midtrans. `confirm_order_payment` juga hanya untuk handler server setelah verifikasi status, nominal, currency, dan reference ke provider.

Reservasi berstatus active tetap mengurangi ketersediaan setelah deadline apabila pembayaran belum pasti. `payments.review_reason` membedakan `provider_unknown` dari `late_payment`. Review karena provider belum pasti dapat kedaluwarsa setelah server memverifikasi belum dibayar; review pembayaran terlambat tidak boleh dilepas dengan alur yang sama. Penjadwal expiry, audit domain lengkap, antrean refund pembayaran terlambat, dan route web belum tersedia.

Tes tambahan: `supabase/tests/orders_reservations.sql`. Tes mencakup order idempoten, penolakan stok yang sedang direservasi, pembayaran berulang, pengurangan stok terjual, akses anonim, expiry setelah rekonsiliasi, expiry berulang, serta pembayaran terlambat yang tidak menghidupkan order atau mengurangi stok. Seluruh tes SQL lulus pada PostgreSQL 16 disposable setelah perbaikan review expiry. Tes ini belum merupakan uji konkurensi dua koneksi atau integrasi provider.

## Hasil pengujian konkurensi dan audit

Runner lokal memverifikasi dua checkout berbeda untuk stok terakhir: tepat satu berhasil, satu ditolak karena stok habis. Dua checkout dengan idempotency key yang sama menghasilkan satu order. Kedua skenario menggunakan koneksi PostgreSQL terpisah.

Migration keempat menambahkan audit transaksi untuk order, pembayaran, reservasi, inventori, penyesuaian stok, dan pengajuan pembatalan. Trigger merekam perubahan dalam transaksi yang sama. Field log memakai allowlist; alamat, WhatsApp, token akses, dan payload provider tidak disalin. Role aplikasi termasuk service role hanya boleh membaca audit log, tidak menghapusnya. Pemilik database tetap memiliki kewenangan administratif.

Seluruh migration dan tes SQL, konkurensi checkout, idempotensi bersamaan, keberadaan audit, penyaringan field pribadi, serta penolakan penghapusan audit oleh service role telah lulus melalui runner lokal. Race konfirmasi pembayaran versus expiry dan pengujian provider tetap perlu dilakukan. Antrean refund, pengiriman, komplain, integrasi Supabase lengkap, dan endpoint aplikasi masih merupakan pekerjaan Milestone 2.
