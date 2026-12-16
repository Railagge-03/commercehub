# CommerceHub: Blueprint MVP

Status: Draft for product owner review  
Tanggal: 2026-12-09  
Tujuan: Menjadi dasar spesifikasi implementasi. Dokumen ini bukan persetujuan memulai coding.

## 1. Ringkasan produk

CommerceHub adalah toko online tanaman hidup untuk satu bisnis, dengan storefront pelanggan dan dashboard untuk pemilik serta staf. Pengiriman berangkat dari satu lokasi di Surabaya. Katalog awal mengikuti 35 entri di `Tanaman.md`, mencakup tanaman indoor, outdoor, hias daun, dan gantung. Seluruh stok tersedia secara fisik. Harga di daftar masih estimasi, bukan harga jual final.

MVP ditujukan untuk transaksi nyata. Target peluncuran belum ditetapkan. Estimasi volume awal di bawah 100 pesanan per bulan. Nama brand belum ditentukan; CommerceHub adalah nama sementara.

## 2. Pengguna dan tujuan

- Pelanggan membeli satu tanaman per pesanan, membayar digital, menerima informasi pengiriman, dan dapat melaporkan masalah melalui halaman pesanan.
- Pemilik dan staf memakai akun terpisah dengan hak dashboard yang sama.
- Admin mengelola katalog, stok, pesanan, pengiriman manual, komplain, refund manual, dan ringkasan operasional.

### Persona kerja

1. Pembeli tanaman: ingin melihat ukuran, pilihan pot, harga, perawatan, biaya kirim, dan status pesanan.
2. Pemilik toko: ingin menjaga stok lintas website dan kanal lain, mengurus pesanan, serta melihat penjualan dan pengembalian.
3. Staf toko: menjalankan pekerjaan operasional melalui dashboard dengan hak yang sama seperti pemilik.

Persona ini mewakili asumsi desain dari discovery, bukan hasil riset wawancara.

## 3. Ruang lingkup MVP

### Termasuk

- Storefront, pencarian nama, filter kategori, harga, ukuran S/M/L, dan ketersediaan.
- Satu produk dapat masuk beberapa kategori tanpa menggandakan stok.
- Penjualan per paket varian (tanaman + pot plastik) atau per tanaman individual.
- Paket varian memiliki SKU, harga, dan stok sendiri. Ukuran S/M/L menggunakan rentang tinggi per produk; tinggi diukur dari dasar pot hingga titik tertinggi tanaman. Warna pot tetap per varian.
- Listing individual menampilkan tanaman dan pot yang benar-benar dikirim, satu stok, satu harga, tanpa pilihan varian.
- Halaman detail dengan cahaya, penyiraman, dan catatan adaptasi setelah pengiriman.
- Beli sekarang, checkout tamu dengan nama penerima, nomor WhatsApp, dan alamat. Tidak ada akun pelanggan atau keranjang.
- Maksimal satu tanaman per pesanan. Biaya kemasan sudah termasuk harga produk.
- Ongkir otomatis saat checkout untuk layanan JNE/J&T yang tersedia. Jika API ongkir gagal atau tidak memiliki layanan, checkout tidak bisa lanjut bayar.
- Pembayaran digital melalui Midtrans, integrasi diuji di sandbox sebelum produksi.
- Stok ditahan selama 24 jam sejak pesanan dibuat setelah data kontak, alamat, dan ongkir valid. Pembukaan checkout tidak menahan stok.
- Tautan privat untuk melihat pesanan tamu. Informasi alamat dan kontak disamarkan.
- Pembuatan pengiriman manual oleh admin, input resi dan tanggal estimasi tiba, pembaruan status manual.
- Notifikasi WhatsApp dikirim manual melalui tombol dengan pesan siap kirim.
- Pengajuan pembatalan pesanan belum diproses, laporan keterlambatan/paket belum diterima, dan satu kasus komplain aktif per pesanan.
- Komplain kondisi tanaman rusak/mati wajib video unboxing. Salah/kurang barang membutuhkan foto. Tenggat 48 jam mengikuti waktu status diterima dipublikasikan; pelanggan boleh mengajukan setelah paket tiba walau status belum diperbarui.
- Admin merespons komplain maksimal satu hari kerja. Retur ditentukan per kasus; ongkir retur ditanggung toko. Jika retur diminta, pelanggan mengirim dalam tiga hari kerja setelah instruksi dan pengaturan ongkir; admin dapat memperpanjang atau menutup dengan alasan tercatat. Toko memeriksa retur maksimal satu hari kerja.
- Solusi komplain: refund atau penggantian sesuai persetujuan. Ongkir penggantian ditanggung toko. Jika stok tidak ada, pelanggan memilih menunggu maksimal tujuh hari kalender atau refund. Tenggat dimulai dari persetujuan menunggu, atau setelah retur diterima/diperiksa jika retur diwajibkan. Setelah tujuh hari, beralih ke refund. Penggantian dikirim maksimal satu hari kerja setelah stok tersedia dan prasyarat retur selesai.
- Laporan paket hilang/terlambat. Laporan terlambat dapat diajukan setelah estimasi kurir terlewati. Admin mencatat estimasi tiba ketika input resi. Jika kurir menyatakan hilang, pelanggan memilih refund penuh atau penggantian tanpa biaya tambahan; klaim kurir ditangani terpisah.
- Penjualan luar website dicatat sebagai penyesuaian stok dengan alasan dan kanal, tidak masuk laporan penjualan. Stok yang direservasi tidak dapat dikurangi.
- Refund diproses manual oleh admin. Pembatalan sebelum diproses mendapat refund penuh termasuk ongkir; toko menanggung biaya pembayaran yang tidak dikembalikan. Refund diproses maksimal tiga hari kerja setelah persetujuan/kejadian pemicu.
- Dashboard: penjualan dari pembayaran terkonfirmasi, nilai refund, jumlah pesanan per status, produk terlaris, stok menipis, filter tanggal.
- Produk habis tetap tampil. Foto produk dibuat lebih pudar, label “Habis” tetap terbaca, pembelian dinonaktifkan, dan produk habis ditempatkan setelah produk tersedia. Untuk produk varian, status habis hanya pada varian terkait; produk dianggap habis jika seluruh varian habis.
- Audit perubahan penting, termasuk stok, status pesanan, dan refund.

### Ditunda

- Marketplace multi-vendor, akun pelanggan, alamat tersimpan, voucher/promo, ulasan, laba dan biaya operasional, integrasi fulfillment/resi otomatis, notifikasi otomatis, pemulihan tautan mandiri, dan pembelian lebih dari satu tanaman per pesanan.

## 4. Alur utama

### Pembelian

1. Pelanggan mencari atau memfilter katalog, membuka detail, memilih varian jika tersedia.
2. Sistem menampilkan stok, harga, panduan perawatan, kebijakan komplain, dan aturan pengiriman.
3. Pelanggan mengisi nama, WhatsApp, dan alamat.
4. Server memvalidasi produk, stok, tarif pengiriman, pajak, dan total. Harga dari browser tidak dipercaya.
5. Pelanggan membuat pesanan. Transaksi database mengunci/memeriksa stok dan membuat reservasi 24 jam secara atomik.
6. Sistem membuat transaksi Midtrans dan menyimpan referensi pembayaran. Pelanggan menerima tautan privat.
7. Webhook diverifikasi dan diproses idempoten. Pembayaran sukses mengubah status pesanan dan reservasi menjadi terjual.
8. Jika 24 jam lewat tanpa pembayaran terkonfirmasi, pesanan dibatalkan dan stok dilepas. Jika pembayaran terkonfirmasi setelah kedaluwarsa, pesanan tidak diaktifkan kembali dan refund penuh diproses maksimal tiga hari kerja sejak verifikasi.
9. Admin mengirim paling lambat satu hari kerja setelah pembayaran, dengan akhir pekan/libur dihitung ke hari kerja berikutnya. Operasional Senin-Jumat, selain hari libur nasional, tanpa cutoff jam.
10. Admin memasukkan kurir, resi, estimasi tiba. Status diperbarui manual. Pelanggan melihat status lewat tautan.

### Pembatalan dan pengembalian dana

- Pesanan belum dibayar dapat dibatalkan pelanggan. Sistem memeriksa status pembayaran dan menutup sesi pembayaran sebelum melepas stok.
- Jika pembayaran telah sukses, permintaan menjadi pengajuan yang perlu disetujui admin selama pesanan belum diproses.
- Refund diselesaikan di dashboard penyedia pembayaran atau transfer sesuai metode, lalu admin mencatat nominal, referensi, dan bukti. Status selesai hanya setelah dana berhasil dikembalikan.

### Komplain dan pengiriman

- Satu kasus aktif per pesanan memuat pesan dan bukti pelanggan/admin.
- Permintaan peninjauan ulang setelah ditutup masuk melalui WhatsApp; admin membuka kembali kasus yang sama dan mencatat alasan.
- Paket terlambat, dinyatakan diterima tetapi belum diterima, atau hilang dilaporkan dari halaman pesanan. Laporan keterlambatan tidak otomatis memicu refund.

## 5. Aturan transaksi

- Semua nominal disimpan sebagai integer rupiah; total dihitung ulang di server dari harga aktif, pajak yang berlaku, dan tarif pengiriman yang didapat server.
- Harga file tanaman adalah estimasi. Admin menetapkan harga jual sebelum aktivasi.
- Pajak: pemilik menyatakan harga sudah termasuk PPN. Tarif, dasar pengenaan, dan perlakuan pajak setiap produk harus dikonfirmasi ahli pajak sebelum transaksi produksi.
- Satu pesanan berisi satu unit dari satu listing/varian. Batas ini juga menghindari perhitungan paket gabungan sebelum standar kemasan tersedia.
- Reservasi stok harus atomik dan memiliki waktu kedaluwarsa. Pekerjaan kedaluwarsa aman dijalankan ulang.
- Pembayaran dan webhook menggunakan idempotency key/provider reference unik. Nominal dan mata uang notifikasi harus cocok dengan order yang tersimpan sebelum status berubah.
- Pembayaran terlambat setelah reservasi habis ditangani sebagai kasus refund, tidak menghidupkan pesanan.
- Status order dan pembayaran dipisahkan agar status kirim/komplain tidak merusak catatan finansial.

## 6. Status yang diusulkan

Order: `pending_payment` → `paid` → `processing` → `shipped` → `delivered`; jalur terminal `cancelled`. Permintaan pembatalan setelah dibayar dicatat sebagai entitas/keadaan tersendiri, bukan menghapus status finansial.

Payment: `pending` → `paid` atau `expired`; refund: `not_requested` → `requested` → `approved` → `processing` → `succeeded`/`failed`.

Shipment: `not_created` → `shipped` → `delivered`, dengan laporan `delayed`, `not_received`, atau `lost` dicatat sebagai kasus, bukan status kurir palsu.

Complaint: `open` → `under_review` → `awaiting_customer`/`awaiting_return`/`awaiting_replacement` → `resolved`/`closed`, dengan audit untuk reopen.

Transisi final harus divalidasi di server dan dicatat di audit log.

## 7. Arsitektur yang diusulkan

### Stack

Next.js dan TypeScript strict untuk web dan endpoint server; Supabase PostgreSQL, Auth, dan Storage; Tailwind dan shadcn/ui; Zod untuk validasi; Recharts hanya jika dashboard membutuhkan grafik. Arsitektur awal modular monolith, bukan layanan terpisah, agar transaksi dan operasi sederhana untuk volume awal.

### Batas modul

- Storefront/catalog: membaca katalog aktif, kategori, filter, dan stok publik.
- Checkout/order: validasi harga, ongkir, reservasi dan pembuatan order.
- Payment adapter: membuat transaksi Midtrans dan memverifikasi notifikasi.
- Shipping adapter: mengambil estimasi JNE/J&T dari penyedia API yang akan dipilih.
- Admin: katalog, persediaan, pesanan, pengiriman, komplain, refund, laporan, akun staf.
- Media: foto produk publik dan bukti komplain privat.

### Integrasi

- Midtrans: secret hanya server-side; webhook signature diverifikasi, notifikasi diambil sebagai fakta hanya setelah autentikasi dan pencocokan order; proses idempoten.
- Ongkir: adapter terhadap agregator/provider yang mendukung JNE dan J&T. Belum ada akun API; kompatibilitas tanaman, rute, tarif, batas ukuran, dan ketentuan provider harus dibuktikan sebelum checkout produksi.
- Pengiriman: admin membeli/membuat label di kanal kurir, mencatat resi dan estimasi. Tidak ada klaim API tracking otomatis.
- WhatsApp: tautan `wa.me` dengan teks yang disiapkan admin. Tidak ada pengiriman otomatis.

## 8. Skema database konseptual

Semua tabel bisnis memiliki `id`, `created_at`, dan bila relevan `updated_at`. Gunakan foreign key, constraint, indeks, serta RLS. Detail implementasi migration dan RPC perlu dirancang sebelum milestone backend.

- `stores`: satu toko saat ini, zona waktu `Asia/Jakarta`, mata uang `IDR`, alamat asal pengiriman.
- `staff_profiles`: `user_id` dari Supabase Auth, nama, status. Hak pemilik/staf setara pada MVP.
- `categories`: nama, slug, status. Relasi many-to-many melalui `product_categories`.
- `products`: nama, slug, nama ilmiah, deskripsi, model jual (`variant_pack`/`individual`), panduan cahaya, penyiraman, adaptasi, status publikasi.
- `product_media`: produk/varian, storage path, alt text, urutan.
- `variants`: produk, SKU, label ukuran, rentang tinggi, warna pot, harga IDR, PPN included, berat/dimensi paket, aktif.
- `inventory_items`: varian atau produk individual, kuantitas fisik (individual bernilai satu), kuantitas ditahan turunan dari reservasi aktif atau terjaga transaksi.
- `inventory_adjustments`: item, delta, kanal/alasan, staf pelaku, catatan. Penyesuaian tidak boleh membuat stok tersedia negatif atau mengambil stok terreservasi.
- `orders`: nomor publik acak, token akses privat berupa hash, data kontak/alamat snapshot terenkripsi atau dibatasi akses, subtotal, tax breakdown, shipping quote snapshot, total IDR, status order, deadline pembayaran.
- `order_items`: snapshot nama/SKU/varian/harga/kuantitas/berat. Kuantitas satu.
- `stock_reservations`: order/item, kuantitas, mulai, kedaluwarsa, status. Constraint/transaksi mencegah double sale.
- `payments`: provider, provider reference, amount, currency, status, metadata minimum, waktu konfirmasi. Unik pada referensi provider.
- `payment_events`: event/provider id unik, hasil verifikasi, waktu pemrosesan, untuk idempotency dan audit.
- `shipments`: order, kurir, resi, estimasi tiba, waktu serah dan terima sumber kurir, status publik.
- `cancellations`: pemohon, alasan, status review, keputusan/pelaku/waktu.
- `refunds`: jumlah, alasan, metode, referensi, bukti, status, tenggat dan waktu selesai.
- `cases`: satu kasus aktif per order melalui partial unique constraint, tipe, status, tenggat, hasil, reopen log.
- `case_messages` dan `case_evidence`: penulis, isi, storage path privat, mime/ukuran, waktu. Video unboxing wajib untuk kerusakan/mati; foto cukup untuk salah/kurang barang.
- `audit_logs`: aktor, aksi, entitas, perubahan relevan, waktu; tanpa menyalin data sensitif berlebih.

Poin privasi: token akses disimpan sebagai hash; alamat dan nomor telepon hanya terlihat oleh staf yang berwenang dan disamarkan pada view pelanggan. Bukti kasus harus di bucket privat dengan signed URL singkat. Kebijakan retensi dan penghapusan media perlu ditetapkan.

## 9. API dan antarmuka server

Endpoint konseptual, seluruh input divalidasi server-side:

- `GET /api/catalog`, pencarian dan filter.
- `GET /api/products/{slug}`.
- `POST /api/shipping/quote`, alamat tujuan dan item, tarif dari provider.
- `POST /api/orders`, validasi ulang produk, ongkir dan stok; membuat order/reservasi.
- `POST /api/payments/midtrans/notification`, verifikasi autentik dan idempoten.
- `GET /api/orders/{token}`, baca status dengan token privat dan data tersamarkan.
- `POST /api/orders/{token}/cancel`, pembatalan pending atau pengajuan review sesuai status pembayaran.
- `POST /api/orders/{token}/cases`, buka kasus atau tambahkan ke kasus aktif.
- `POST /api/orders/{token}/evidence`, unggah bukti ke storage privat dengan batas tipe dan ukuran.
- Endpoint admin terproteksi untuk produk, stok, pesanan, resi, status diterima, keputusan kasus, refund, laporan, dan akun staf.

Rate limit diterapkan pada quote, pembuatan order, lookup token, upload bukti, dan webhook sesuai karakter endpoint. Jangan mencatat token akses, secret, atau data pembayaran sensitif ke log.

## 10. Keamanan dan privasi

- RLS deny-by-default. Katalog publik hanya membaca produk aktif dan field publik.
- Operasi admin memerlukan sesi terautentikasi dan role terdaftar; service role hanya server-side.
- Endpoint publik dengan token order memakai token acak berentropi tinggi, disimpan sebagai hash, rate limited, dan hanya menampilkan data minimum.
- Signed URL untuk bukti privat berumur pendek. Validasi tipe konten dan ukuran upload; nama file tidak dipercaya.
- Webhook memverifikasi signature, status transaksi, nominal, mata uang, order reference, dan state transition.
- Stok dan order dibuat dalam transaksi database dengan perlindungan konkurensi.
- Audit log untuk perubahan stok, order, refund, staf, dan hasil kasus.
- Backup database, kebijakan retensi media, pengelolaan secret, dan pemulihan insiden harus disepakati sebelum produksi.
- Kebijakan privasi, syarat transaksi, kebijakan refund/komplain, dan persetujuan pemrosesan data harus tersedia sebelum transaksi nyata.

## 11. Halaman dan UX

Pelanggan: beranda/katalog, hasil pencarian/filter, detail produk, checkout, hasil pembuatan pesanan/pembayaran, halaman pesanan, formulir kasus dan percakapan.

Admin: login, ringkasan, produk/varian, stok dan penyesuaian, daftar/detail pesanan, input pengiriman, kasus, refund, staf.

Setiap tampilan data mencakup loading, kosong, dan error. Status stok habis dibedakan dengan foto pudar dan teks yang tetap kontras. Semua kontrol dapat dipakai keyboard; target sentuh minimal 44px. Desain visual belum disepakati, sehingga implementasi UI memerlukan arahan brand sebelum dibuat.

## 12. Analisis pasar dan risiko bisnis

Target bisnis awal adalah satu toko tanaman yang menjual via website dan kanal lain. Diferensiasi operasional yang sudah jelas adalah stok bersama lintas kanal dan opsi listing individual tanaman yang benar-benar dikirim. Data kompetitor, ukuran pasar, biaya akuisisi, dan wawancara pembeli belum tersedia; blueprint ini tidak membuat klaim pasar tanpa sumber.

Risiko utama:

- Kelayakan pengiriman tanaman hidup dan cakupan JNE/J&T berbeda menurut rute/layanan.
- Tarif otomatis sulit akurat tanpa berat/dimensi kemasan setiap varian.
- Estimasi pajak memerlukan validasi status PKP dan perlakuan produk.
- Manual tracking berisiko memperlambat hitung komplain; tenggat website harus konsisten.
- Video bukti besar menaikkan biaya storage dan butuh kebijakan retensi.
- Link privat dapat diteruskan pihak lain; mitigasi berupa token kuat dan penyamaran data.
- Refund manual menuntut rekonsiliasi dan audit yang disiplin.
- Harga daftar masih estimasi; harga dan stok varian belum dirinci.

## 13. MVP acceptance criteria

- Pelanggan dapat membeli satu unit tanaman tersedia dan server menghitung ulang nilai produk, pajak, dan ongkir.
- Dua checkout bersamaan untuk stok terakhir tidak dapat sama-sama berhasil.
- Reservasi berakhir 24 jam dan stok kembali tersedia; pembatalan pending melepaskan stok hanya setelah status pembayaran dipastikan.
- Webhook valid berulang tidak menggandakan order, stok terjual, atau perubahan pembayaran.
- Pembayaran terlambat tidak mengaktifkan order kedaluwarsa dan memunculkan pekerjaan refund.
- Tautan privat membuka ringkasan yang disamarkan; nomor order saja tidak memberi akses.
- Admin dapat mengelola stok bersama dan sistem menolak penyesuaian yang mengambil reservasi.
- Kasus menerapkan tipe bukti, tenggat, batas satu kasus aktif, dan audit keputusan.
- Tarif yang gagal menghentikan checkout dengan pesan yang dapat ditindaklanjuti.
- Seluruh operasi admin terlindungi; tidak ada secret di bundle browser.
- UI memiliki loading/empty/error, responsif, keyboard accessible, dan kontras memadai.

## 14. Strategi pengujian

- Unit: kalkulasi harga/PPN, aturan tenggat, transisi order/refund/kasus.
- Integrasi database: reservasi bersamaan, expiry job berulang, foreign key/RLS dan audit.
- Integrasi provider: sandbox Midtrans, signature invalid, event duplikat/terlambat; ongkir dengan response valid, kosong, timeout, dan error.
- End-to-end: beli produk varian, beli listing individual, batal pending, payment success/expiry, komplain, retur, refund, serta admin input resi.
- Keamanan: akses token order, RLS lintas role, upload berbahaya, rate limit, webhook replay.
- Operasional: backup/restore dan rekonsiliasi pembayaran.

## 15. Deployment dan operasi

Usulan deployment web pada platform yang mendukung Next.js, Supabase hosted untuk Postgres/Auth/Storage, domain dan TLS, environment terpisah development/staging/production, secret manager, log terpantau tanpa data sensitif, backup database, serta prosedur rollback. Vendor dan tier belum dipilih karena anggaran bulanan belum ditentukan. Jalur go-live wajib meliputi verifikasi merchant, sandbox, migrasi, webhook production, API ongkir, kebijakan legal, pengukuran paket, dan dry run pengiriman.

## 16. Roadmap milestone

1. Finalisasi blueprint, validasi aturan pajak, ongkir, kebijakan, brand, harga, ukuran dan stok paket.
2. Inisialisasi proyek, konfigurasi lingkungan, lint/typecheck, struktur minimal.
3. Database, migrasi, RLS, autentikasi admin, audit, domain order/inventory.
4. Katalog, checkout, shipping quote, Midtrans, reservation/expiry.
5. Admin operasional, pengiriman manual, akses order privat, kasus dan refund.
6. UI responsive, aksesibilitas, laporan, persiapan produksi.
7. Pengujian keamanan/integrasi, dry run, peluncuran.

Milestone implementasi dimulai setelah spesifikasi ini direview dan disetujui. Setiap milestone dilaporkan dengan perubahan file, keputusan, verifikasi, temuan, risiko, dan rencana berikutnya.

## 17. Keputusan yang masih perlu dikonfirmasi

1. Harga final setiap tanaman dan detail SKU/varian, ukuran, warna pot, stok.
2. Status PKP, tarif/dasar PPN, bukti faktur yang dibutuhkan.
3. Provider API ongkir, akun, cakupan JNE/J&T untuk tanaman hidup, tarif, dimensi dan rute terlarang.
4. Berat dan dimensi paket tiap varian, serta verifikasi batas satu tanaman/pesanan.
5. Hari libur nasional: sumber kalender yang dipakai sistem dan apakah tenggat kerja memakai kalender Indonesia.
6. Penyimpanan dan retensi data pelanggan, video, foto, log audit.
7. Persyaratan legal: syarat layanan, privasi, retur, komplain, tanaman hidup dan pengiriman.
8. Nama brand, logo, domain, dan arahan visual sebelum UI.
9. Anggaran dan pilihan hosting/storage.
10. Batas nominal refund sebagian untuk komplain dan rekonsiliasi transfer manual. Hak admin tetap sama sesuai discovery.

## 18. Batas kelengkapan draft

Dokumen ini merupakan baseline kebutuhan dan rancangan konseptual. Kontrak API lengkap (payload, response, error), schema SQL/migrations, diagram use case/ERD, serta estimasi biaya dengan harga provider terkini belum disusun. Semua diperlukan dalam finalisasi blueprint sebelum implementasi terkait disetujui. Analisis pasar masih berupa hipotesis, bukan riset kompetitor terverifikasi.

Untuk anggaran, komponen yang perlu dihitung adalah hosting web, database/Auth, penyimpanan dan bandwidth foto/video, API ongkir, domain, serta backup. Biaya gateway dihitung terpisah dari biaya tetap bulanan. Tidak ada nominal vendor yang diklaim sebelum paket dan harga resminya diperiksa.

Ketentuan teknis tambahan untuk finalisasi:

- Transaksi database tidak boleh ditahan selama memanggil provider eksternal. Buat reservasi dahulu, lalu panggil provider dengan referensi stabil dan rekonsiliasi kegagalan/timeout.
- Kedaluwarsa lokal, pembatalan provider, dan webhook dapat berlomba. Kunci transisi order secara atomik dan gunakan status provider yang terverifikasi; refund tidak boleh melebihi dana yang diterima dikurangi refund sukses sebelumnya.
- Target pembatalan otomatis tepat 24 jam adalah aturan bisnis. Jika konfirmasi provider belum pasti, tampilkan status rekonsiliasi dan jangan menjanjikan stok aman dijual kembali sebelum risiko pembayaran diselesaikan. Perilaku ini perlu diuji terhadap metode pembayaran yang dipilih.
- Token order harus memberi akses hanya pada order terkait. Hindari kebocoran melalui analytics, referrer, cache publik, dan log. Pemulihan melalui admin memerlukan bukti transaksi, bukan nomor WhatsApp saja.
- Hak akun pemilik dan staf tetap sama; pembuatan akun admin harus melalui proses terproteksi, bukan pendaftaran publik yang memberi hak staf.
- Tenant/store ID menyediakan ruang migrasi untuk multi-vendor, tetapi onboarding seller, settlement, isolasi tenant, dan komisi membutuhkan rancangan lanjutan; dukungan marketplace belum tersedia.

## Lampiran A: Katalog sumber

Daftar di `Tanaman.md` berisi 35 entri:

- Indoor (10): Monstera Deliciosa, Janda Bolong, Sri Rejeki, Philodendron Pink Princess, Peace Lily, Calathea, Lidah Mertua, Sirih Gading, Rubber Plant, ZZ Plant.
- Outdoor (10): Bougenville, Kembang Sepatu, Kamboja Jepang, Petunia, Pucuk Merah, Bunga Kertas, Melati, Mawar Mini, Lavender, Euphorbia.
- Hias daun (8): Keladi Hias, Kuping Gajah, Alocasia Polly, Fittonia, Calathea Makoyana, Dieffenbachia, Syngonium, Anthurium.
- Gantung (7): String of Pearls, Daun Dollar, Adam Hawa, English Ivy, Lili Paris, Tradescantia Zebrina, Sirih Gading Gantung.

Harga dan nama ilmiah ditarik dari file sumber; jangan diperlakukan sebagai data terverifikasi atau harga jual final. Sirih Gading dan Sirih Gading Gantung memiliki nama ilmiah sama namun merupakan entri berbeda pada sumber.
