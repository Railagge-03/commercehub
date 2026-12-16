# Media Storage

## Endpoint

`Authorization: Bearer <credential>` wajib. Credential adalah JWT staf atau token order tamu. Jangan kirim token lewat URL.

- `POST /api/media?storeId=<uuid>`: staf aktif mengunggah foto produk. Body berupa berkas mentah dengan Content-Type yang sesuai. Respons 201 berisi `path` dan `url` publik. Pengaitan path ke produk dilakukan oleh fitur katalog berikutnya.
- `POST /api/media?caseId=<uuid>`: staf toko atau pemegang token order terkait mengunggah bukti kasus yang belum ditutup. Respons 201 berisi ID bukti.
- `GET /api/media?id=<uuid>`: otorisasi yang sama, menghasilkan signed URL bukti selama 60 detik. URL tersebut merupakan bearer credential sampai kedaluwarsa.

Foto JPEG/PNG/WebP dibatasi 5 MiB; video MP4/WebM khusus bukti dibatasi 25 MiB. Ini batas teknis awal, bukan kebijakan retensi. Header format dan signature awal berkas diperiksa; ini bukan decoding penuh atau pemindaian malware. Nama object dibuat acak oleh server.

Bucket `product-images` publik dan `case-evidence` privat. Tidak ada policy akses langsung browser untuk menulis object atau membaca bukti privat. Server memverifikasi staf melalui Auth dan profil aktif, atau mencocokkan hash token order. Credential tidak dikembalikan dalam respons maupun dicatat oleh handler.

Pembatasan database: 30 permintaan media per menit per staf/order setelah otorisasi. Perlindungan trafik anonim/credential invalid di reverse proxy masih diperlukan sebelum produksi. Respons API memakai no-store. Penulisan object dan metadata bukan satu transaksi: kegagalan metadata memicu penghapusan object, tetapi kegagalan cleanup atau proses terhenti tetap memerlukan rekonsiliasi orphan sebelum produksi.

## Pengujian

`python3 supabase/tests/run-integration.py` menjalankan stack Supabase disposable pada port 553xx, migration, tes SQL, aplikasi lokal, dan pengujian Auth/REST/Storage/endpoint. Memerlukan Supabase CLI, Docker, Python 3, curl, dan dependency aplikasi terpasang. Runner menghentikan aplikasi dan menghapus volume stack yang dibuatnya. Konfigurasi sementara berada di `/tmp/opencode`; jangan bagikan isinya sebagai konfigurasi produksi.

Hasil 10 Desember 2026: upload bukti dengan token order, unduhan signed URL pelanggan/staf, foto publik, penolakan token salah, staf suspended, store lain, bypass Storage, format palsu, dan batas ukuran lulus. Runner PostgreSQL, lint, dan typecheck juga lulus.

Migration ketujuh menegakkan maksimal 10 berkas per kasus dengan lock baris kasus. Pengujian dua upload bersamaan ketika sudah ada sembilan bukti menghasilkan satu respons 201 dan satu 409, tepat sepuluh metadata dan sepuluh object tersisa. Object dari upload yang ditolak dibersihkan. Trigger juga menolak insert bukti ke kasus yang sudah ditutup; skenario penutupan bersamaan belum diuji.

Belum mencakup upload video end-to-end, kedaluwarsa signed URL berdasarkan waktu, worker retensi, audit media, maupun penutupan kasus yang berlomba dengan upload. Storage tidak menentukan kelayakan/tenggat komplain; RPC alur komplain masih perlu diterapkan. Midtrans belum diuji karena kode integrasi dan key sandbox belum tersedia. Keputusan operasional yang disetujui dicatat di `docs/approved-decisions.md`.
