# Milestone 2: verifikasi database lokal

Tanggal: 2026-12-10

## Cakupan sesi

Melanjutkan migration kelima yang sudah tersedia dengan tes pengiriman, komplain, refund, dan konkurensi pembayaran/expiry. Tidak ada perubahan migration dalam sesi ini.

## Perubahan

- `supabase/tests/fulfillment_cases_refunds.sql`: fixture dua toko, pengiriman, komplain, pesan, bukti, dan refund. Semua fixture di-rollback.
- `supabase/tests/run-local.py`: tambahan dua permintaan refund bersamaan serta konfirmasi pembayaran dan expiry bersamaan sebelum/sesudah deadline.

## Perilaku yang diperiksa

- Waktu barang diterima tidak boleh sebelum pengiriman.
- Satu order hanya mempunyai satu komplain aktif; penutupan membutuhkan timestamp.
- Bukti tidak dapat dikaitkan dengan pesan dari komplain lain.
- Alokasi refund tidak melebihi pembayaran; refund sukses memerlukan referensi transfer dan tidak dapat diubah.
- Dua permintaan refund Rp70.000 untuk pembayaran Rp110.000 menghasilkan satu alokasi berhasil.
- Staf aktif hanya melihat data tokonya; staf suspended tidak melihat baris; anonim tidak memiliki akses tabel. Mutasi langsung oleh staf ditolak.
- Pembayaran dan expiry sebelum deadline berakhir paid/consumed dengan stok berkurang tepat satu.
- Setelah deadline, pembayaran masuk review late_payment dan stok tidak dikurangi. Jika expiry menang lebih dulu, order cancelled/reservasi expired. Jika konfirmasi menang lebih dulu, order pending_payment/reservasi active tetap menunggu rekonsiliasi. Tes menerima kedua hasil sah; penjadwalan koneksi tidak memaksa pemenang tertentu.

## Verifikasi

Perintah: `python3 supabase/tests/run-local.py`.

Hasil: exit code 0. Lima migration, empat berkas tes SQL, konkurensi checkout/idempotensi/refund, pemeriksaan audit, serta kedua skenario pembayaran/expiry lulus. Pada run terakhir, expiry menang pada skenario lewat deadline: order cancelled, payment review late_payment, reservasi expired, stok tetap satu.

Runner menggunakan PostgreSQL 16 disposable, menerapkan seluruh migration dan menjalankan seluruh berkas tes SQL. Role serta fungsi identitas Supabase disimulasikan. Ini menguji kontrak database, bukan layanan Supabase atau pembayaran eksternal.

## Status dan pekerjaan berikutnya

Milestone 2 belum selesai sebagai fitur aplikasi. Tabel pengiriman/komplain/refund sudah tersedia, tetapi RPC alur bisnis, tenggat komplain, audit untuk tabel migration kelima, antrean refund pembayaran terlambat, dan endpoint server masih perlu dikerjakan. Tes ini belum membuktikan SLA atau alur end-to-end tersebut.

Integrasi Supabase Auth/Storage dan sandbox Midtrans belum diuji. Pengujian konkurensi mencakup skenario tertentu, bukan seluruh kemungkinan jadwal transaksi. Tidak ada migration remote yang dijalankan pada sesi ini.

## Pengujian lanjutan: Supabase lokal asli

Dilakukan pada 2026-12-10 menggunakan CLI Supabase 3.1.0 dengan stack terpisah di `/tmp/opencode/commercehub-integration-20261210`. Bagian ini memperbarui batasan pengujian Auth/Storage pada catatan sebelumnya.

- **PASS:** kelima migration diterapkan melalui `supabase migration up --local` pada stack lokal.
- **PASS:** keempat berkas tes SQL dijalankan melalui `psql` pada database Supabase, memakai role dan fungsi Auth bawaan, bukan simulasi runner PostgreSQL.
- **PASS:** user fixture dibuat melalui Auth Admin API dan berhasil login melalui password grant.
- **PASS:** JWT user tanpa profil staf tidak dapat melihat toko melalui REST.
- **PASS:** setelah provisioning profil staf aktif, JWT hanya dapat melihat satu toko yang ditugaskan, bukan toko fixture lain.
- **PASS:** pembacaan order melalui REST oleh anonim ditolak.
- **PASS:** setelah profil staf diubah menjadi suspended, JWT yang sama tidak lagi dapat melihat toko.
- **PASS:** endpoint daftar bucket Storage merespons sukses.
- **PASS:** profil staf, toko, dan user Auth fixture dibersihkan setelah pengujian HTTP. Fixture SQL di-rollback.

Pengujian HTTP dilakukan sebagai probe sekali jalan; belum ditambahkan sebagai runner regresi permanen. Tidak ada request ke project Supabase remote atau Midtrans pada pengujian ini.

### Blocker yang terkonfirmasi

1. Bucket `product-images` dan `case-evidence` belum tersedia. Upload, signed URL, dan pembatasan akses bukti belum diuji; respons API Storage saja tidak membuktikan alur tersebut.
2. `MIDTRANS_SERVER_KEY` kosong pada konfigurasi lokal. Kode integrasi checkout/webhook juga belum tersedia di `src`, sehingga pembayaran sandbox, signature webhook, dan rekonsiliasi provider belum dapat diuji.
3. UI autentikasi admin dan endpoint domain belum tersedia. Tes Auth/REST di atas memverifikasi layanan dan RLS, bukan alur aplikasi end-to-end.

Langkah berikutnya membutuhkan implementasi bucket/policy dan route terkait, lalu adapter Midtrans sandbox beserta konfigurasi sandbox sebelum pengujian end-to-end.
