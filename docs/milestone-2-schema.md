# Milestone 2: schema database dan matriks akses

Status: Rancangan untuk review, belum diterapkan ke Supabase  
Tanggal: 2026-12-09  
Sumber kebutuhan: `docs/commercehub-blueprint.md`

## 1. Batas dan keputusan

Rancangan ini menyiapkan schema untuk satu toko tanaman, checkout tamu, stok bersama kanal, pembayaran Midtrans, tarif JNE/J&T melalui provider yang belum dipilih, pengiriman manual, komplain, dan refund manual. Model membawa `store_id` pada data katalog/order untuk memudahkan pemisahan data di masa depan, tetapi belum mengimplementasikan marketplace, seller, komisi, atau settlement.

Prinsip implementasi:

- Uang disimpan sebagai `bigint` rupiah, kuantitas sebagai integer.
- Harga, alamat, deskripsi barang, pajak, berat/dimensi, dan ongkir disalin sebagai snapshot ke order agar transaksi lama tidak berubah saat katalog diedit.
- Status pembayaran, order, shipment, refund, dan case terpisah.
- Browser tidak mendapat akses langsung ke tabel order, payment, stock, webhook event, audit, atau bukti. Operasi sensitif lewat route server dan fungsi database yang ditentukan.
- Semua tabel bisnis memakai RLS. Policy publik tidak memberi akses baris langsung pada data personal/order.
- Token order dibuat dengan CSPRNG minimal 32 byte, hanya hash SHA-256 yang disimpan. Token mentah hanya dikirim sekali pada respons pembuatan order dan tidak dicatat di log.
- Tidak ada autentikasi pelanggan. Link token adalah bearer credential. Detail alamat dan WhatsApp tidak pernah dikembalikan endpoint order publik.

## 2. Entitas dan kolom

Kolom umum seluruh tabel: `id uuid primary key default gen_random_uuid()`, `created_at timestamptz not null default now()`. Tabel yang dapat diedit juga memiliki `updated_at timestamptz not null default now()` melalui trigger bersama. Gunakan `timestamptz` untuk semua waktu.

### Identitas toko dan staf

#### `stores`

- `id uuid`.
- `name text not null`.
- `slug text not null unique`.
- `currency char(3) not null default 'IDR' check (currency = 'IDR')`.
- `timezone text not null default 'Asia/Jakarta'`.
- `origin_address jsonb not null`, akses server/admin saja.
- `active boolean not null default true`.

Satu baris awal. Jangan menyimpan rahasia provider di tabel ini.

#### `staff_profiles`

- `user_id uuid primary key references auth.users(id) on delete restrict`.
- `store_id uuid not null references stores(id)`.
- `display_name text not null`.
- `status text not null check (status in ('active','suspended'))`.
- `created_at`, `updated_at`.

Pemilik dan staf mempunyai izin sama. Pembuatan user dilakukan oleh operator tepercaya melalui Supabase Auth; tidak ada route signup publik. User Auth tanpa profil aktif tidak memiliki hak admin.

### Katalog

#### `categories`

- `store_id uuid not null references stores(id)`.
- `name text not null`, `slug text not null`, `description text`.
- `sort_order integer not null default 0`, `active boolean not null default true`.
- Unique `(store_id, slug)`.

#### `products`

- `store_id uuid not null references stores(id)`.
- `slug text not null`, `name text not null`, `scientific_name text`.
- `description text not null default ''`.
- `sales_mode text not null check (sales_mode in ('variant_pack','individual'))`.
- `care_light text`, `care_watering text`, `care_adaptation text`.
- `publication_status text not null check (publication_status in ('draft','active','archived'))`.
- `created_by uuid references auth.users(id)`.
- Unique `(store_id, slug)`.

Kategori many-to-many lewat `product_categories(store_id, product_id, category_id)` dengan unique `(product_id, category_id)`. Constraint/trigger memastikan product dan category berasal dari store yang sama.

#### `product_variants`

- `store_id`, `product_id`.
- `sku text not null`, unik `(store_id, sku)`.
- `name text not null`, misalnya ukuran dan paket pot yang siap jual.
- `size_label text check (size_label in ('S','M','L'))`.
- `height_min_mm integer`, `height_max_mm integer`, diukur dari dasar pot sampai ujung tertinggi.
- `pot_color text not null`, `pot_type text not null default 'plastic'`.
- `price_idr bigint not null check (price_idr >= 0)`.
- `tax_included boolean not null default true`.
- `package_weight_g integer`, `package_length_mm integer`, `package_width_mm integer`, `package_height_mm integer`, nullable sampai data diukur.
- `active boolean not null default true`.
- Unique `(product_id, id)` untuk FK komposit inventory/order.

Trigger memastikan parent product memiliki `sales_mode='variant_pack'`. Jangan aktifkan varian untuk checkout selama berat atau ukuran yang diwajibkan provider belum tersedia.

#### `product_media`

- `store_id`, `product_id`, `variant_id nullable`.
- `storage_path text not null`, `alt_text text not null`, `sort_order integer not null default 0`.
- `visibility text not null check (visibility in ('public','private'))`.
- Bucket foto produk public. Bukti komplain tidak memakai tabel/media ini.

### Inventori

#### `inventory_items`

- `store_id`, `product_id`, `variant_id nullable`.
- `individual_listing_id uuid nullable references individual_listings(id)`.
- `on_hand integer not null check (on_hand >= 0)`.
- `low_stock_threshold integer not null default 1 check (low_stock_threshold >= 0)`.
- `active boolean not null default true`.
- Constraint: tepat satu dari variant_id atau individual_listing_id terisi; untuk individual, `on_hand <= 1`.
- Unique masing-masing variant_id dan individual_listing_id; FK komposit memastikan product dan store cocok.

Tabel `individual_listings` memiliki `id`, `store_id`, `product_id`, `sku`, harga, label ukuran, tinggi, warna pot, berat/dimensi, status aktif, dan timestamp. Tipe dan check mengikuti varian. Parent product harus bermode individual. `product_media` menambahkan FK `individual_listing_id`; media tidak boleh sekaligus menunjuk varian dan listing individual. Setiap produk dapat memiliki beberapa listing unik. SKU katalog dikelola melalui registry bersama `sku_registry(id, store_id, sku)` dengan unique `(store_id, sku)` dan FK registry unik pada varian/listing agar tidak bentrok lintas tabel.

#### `inventory_adjustments`

- `store_id`, `inventory_item_id`, `actor_user_id references auth.users(id)`.
- `delta integer not null check (delta <> 0)`.
- `channel text not null check (channel in ('website','whatsapp','marketplace','offline','correction','other'))`.
- `reason text not null`, `note text`.
- `on_hand_before integer not null`, `on_hand_after integer not null`.

Insert adjustment hanya melalui RPC server-side yang mengunci baris inventory dan menolak `on_hand_after < active_reserved_quantity`. Setelah perubahan, tulis audit log dalam transaksi yang sama.

#### `stock_reservations`

- `store_id`, `order_id`, `inventory_item_id`.
- `quantity integer not null default 1 check (quantity = 1)`.
- `reserved_at timestamptz not null`, `expires_at timestamptz not null`.
- `status text not null check (status in ('active','consumed','released','expired'))`.
- `released_at timestamptz`, `release_reason text`.
- Satu reservasi aktif per item-order; index `(expires_at)` untuk expiry worker.

Order creation RPC menjalankan transaksi singkat: `SELECT ... FOR UPDATE` inventory item, menghitung semua reservasi berstatus active termasuk yang melewati deadline dan menunggu rekonsiliasi, menolak jika tersedia nol, membuat order dan reservasi dengan expiry 24 jam. Jangan memanggil provider eksternal di dalam transaksi. Expiry worker memproses kandidat dengan `FOR UPDATE SKIP LOCKED`, cek status pembayaran terverifikasi, lalu expire dan lepas stok secara atomik. Status provider tidak pasti berarti rekonsiliasi, bukan menjual ulang stok.

### Order dan pembayaran

#### `orders`

- `store_id`, `public_number text not null unique` (acak, bukan credential).
- `access_token_hash bytea not null unique`.
- `customer_name text not null`, `customer_whatsapp text not null`, `shipping_address jsonb not null`; hanya server/admin dapat baca.
- `status text not null check (status in ('pending_payment','paid','processing','shipped','delivered','cancelled'))`.
- `currency char(3) not null default 'IDR'`.
- `subtotal_idr bigint not null check >= 0`, `tax_included_idr bigint not null check >= 0`, `shipping_idr bigint not null check >= 0`, `total_idr bigint not null check >= 0`.
- `tax_rate_basis_points integer nullable`, `tax_policy_version text nullable`.
- `shipping_provider text`, `shipping_service text`, `shipping_quote_id text`, `shipping_quote_expires_at timestamptz`, `shipping_quote_snapshot jsonb`.
- `payment_deadline timestamptz not null`, `paid_at timestamptz`, `cancelled_at timestamptz`.
- `idempotency_key text not null`, unique `(store_id, idempotency_key)`.
- `created_at`, `updated_at`.

Tarif quote snapshot hanya menyimpan data yang dibutuhkan untuk bukti transaksi; jangan menyimpan respons provider penuh bila memuat data sensitif.

#### `order_items`

- `store_id`, `order_id`, `inventory_item_id`.
- Snapshot `product_name`, `scientific_name`, `sku`, `variant_name`, `size_label`, `pot_color`.
- `quantity integer not null check (quantity = 1)`.
- `unit_price_idr bigint not null`, `tax_included_idr bigint not null`, `weight_g`, dimensi snapshot.
- Foreign key mencegah item order lintas store.

#### `payments`

- `store_id`, `order_id` unique (satu pembayaran awal per order; percobaan baru perlu dimodelkan sebagai payment attempts jika provider menuntut lebih dari satu).
- `provider text not null check (provider = 'midtrans')`.
- `provider_order_id text not null unique`, `provider_transaction_id text unique`.
- `amount_idr bigint not null`, `currency char(3) not null check (currency='IDR')`.
- `status text not null check (status in ('pending','paid','failed','expired','cancelled','review'))`.
- `provider_status text`, `payment_method text`, `confirmed_at timestamptz`.
- `created_at`, `updated_at`.

#### `payment_events`

- `provider text not null`, `provider_event_key text not null`, `order_id`, `payment_id nullable`.
- `received_at timestamptz not null`, `verified_at timestamptz`, `processed_at timestamptz`.
- `result text not null check (result in ('received','verified','rejected','processed','duplicate','needs_review'))`.
- `payload_hash bytea not null`, `failure_code text`.
- Unique `(provider, provider_event_key)` jika provider menyediakan event id stabil. Jika tidak, deduplikasi memakai kombinasi referensi/status/waktu yang terdokumentasi dan transisi payment tetap idempoten.
- Jangan menyimpan credential, signature mentah, atau payload penuh berisi PII.

### Pembatalan, pengiriman, refund

#### `cancellation_requests`

- `store_id`, `order_id`, `requested_by text check in ('customer','staff','system')`.
- `reason text`, `status text check in ('requested','approved','rejected','completed')`.
- `reviewed_by uuid nullable references auth.users(id)`, `reviewed_at`, `decision_note`.
- Unik satu request aktif per order menggunakan partial unique index.

#### `shipments`

- `store_id`, `order_id unique`.
- `carrier text check in ('jne','jnt','other')`, `service text`, `tracking_number text`.
- `shipped_at timestamptz`, `estimated_delivery_date date`.
- `carrier_delivered_at timestamptz nullable`, `delivered_published_at timestamptz nullable`.
- `status text check in ('not_created','shipped','delivered','delivery_issue')`.
- `last_updated_by uuid references auth.users(id)`.

Status tracking diperbarui admin. `carrier_delivered_at` dan `delivered_published_at` dipisah agar jendela komplain 48 jam tetap dapat dihitung sesuai aturan ketika pembaruan admin terlambat.

#### `refunds`

- `store_id`, `order_id`, `case_id nullable`.
- `reason text check in ('cancellation','complaint','late_payment','lost_shipment','other')`.
- `amount_idr bigint not null check (amount_idr > 0)`.
- `status text check in ('requested','approved','processing','succeeded','failed','rejected')`.
- `method text`, `provider_reference text`, `evidence_path text nullable`.
- `approved_by uuid references auth.users(id)`, `approved_at`, `processed_at`, `succeeded_at`, `deadline_at`.
- Cumulative successful + processing refund tidak boleh melebihi jumlah diterima; ditegakkan oleh RPC dengan lock order/payment.
- Pengembalian uang manual dicatat; dashboard tidak mengklaim transfer otomatis.

### Kasus dan bukti

#### `cases`

- `store_id`, `order_id`.
- `type text check in ('damage_or_dead','wrong_item','missing_item','late_delivery','not_received','lost_package','other')`.
- `status text check in ('open','under_review','awaiting_customer','awaiting_return','awaiting_replacement','resolved','closed')`.
- `opened_at`, `first_response_due_at`, `complaint_deadline_at`.
- `resolution text nullable check in ('refund','replacement','no_action','other')`.
- `closed_at`, `reopened_at`, `reopen_reason`.
- Partial unique index pada `order_id` untuk kasus aktif (`status not in ('resolved','closed')`).

#### `case_messages`

- `store_id`, `case_id`, `author_type text check in ('customer','staff','system')`.
- `author_user_id uuid nullable references auth.users(id)`, `body text not null`.
- Customer diarahkan lewat server menggunakan token order; tidak diberi hak select umum atas tabel.

#### `case_evidence`

- `store_id`, `case_id`, `message_id nullable`.
- `storage_path text not null unique`, `media_kind text check in ('photo','unboxing_video','other')`.
- `mime_type text not null`, `size_bytes bigint not null check > 0`, `uploaded_by_type`.
- Validasi format, ukuran, jumlah, dan kewajiban video dilakukan server sebelum menerima bukti. File disimpan pada bucket privat, nama object acak, signed URL pendek.

### Audit

#### `audit_logs`

- `store_id`, `actor_type text check in ('staff','customer','system','provider')`.
- `actor_user_id uuid nullable references auth.users(id)`.
- `action text not null`, `entity_type text not null`, `entity_id uuid not null`.
- `before jsonb`, `after jsonb`, `request_id text`, `created_at`.
- Immutable untuk role aplikasi; jangan menulis alamat, token, secret, atau payload pembayaran penuh. Perubahan penting ditulis di transaksi domain yang sama.

## 3. Relasi ringkas

```text
stores
 ├── categories ──< product_categories >── products ──< product_media
 ├── products ──< product_variants ── inventory_items
 ├── products (individual listing) ─────── inventory_items
 ├── orders ──< order_items >── inventory_items
 │     ├── stock_reservations
 │     ├── payments ──< payment_events
 │     ├── cancellation_requests
 │     ├── shipments
 │     ├── refunds
 │     └── cases ──< case_messages
 │                  └──< case_evidence
 └── inventory_adjustments / audit_logs
```

Produk individual memiliki banyak individual_listings, masing-masing terhubung ke satu inventory item dan foto objek yang benar-benar dikirim.

## 4. Matriks akses

| Data/aksi                                               | Pengunjung | Pemegang link order                             | Staf aktif                                                         | Server/webhook                    |
| ------------------------------------------------------- | ---------- | ----------------------------------------------- | ------------------------------------------------------------------ | --------------------------------- |
| Kategori dan produk aktif, field katalog publik         | Baca       | Baca                                            | CRUD                                                               | Baca/tulis sesuai domain          |
| Produk draft, harga internal, stok rinci dan adjustment | Tidak      | Tidak                                           | Baca/tulis                                                         | Baca/tulis                        |
| Ringkasan order tersamarkan                             | Tidak      | Baca order yang tokennya cocok                  | Baca/tulis semua order toko                                        | Baca/tulis                        |
| Nama, WhatsApp, alamat lengkap                          | Tidak      | Tidak                                           | Baca sesuai operasional                                            | Baca sesuai kebutuhan             |
| Pembayaran dan event webhook                            | Tidak      | Ringkasan status saja                           | Baca, aksi refund sesuai alur                                      | Tulis lewat handler terverifikasi |
| Bukti komplain                                          | Tidak      | Baca kasus order terkait via signed URL singkat | Baca kasus toko                                                    | Tulis setelah validasi            |
| Audit log                                               | Tidak      | Tidak                                           | Baca                                                               | Tulis; tidak update/delete        |
| Staff profile                                           | Tidak      | Tidak                                           | Baca profil sendiri dan daftar staf minimum; tidak mengelola akses | Provisioning tepercaya            |

Pemilik dan staf memiliki hak sama sesuai discovery. Kolom sensitif tidak aman dilindungi hanya dengan menyembunyikan di UI. Karena Postgres RLS tidak membatasi kolom per baris secara praktis, tabel `orders` sensitif tidak diberi SELECT anon/authenticated; server mengembalikan DTO terpilih setelah validasi token. Admin API memerlukan user JWT dan profil staff aktif, memakai akses user-scoped/RLS atau fungsi `SECURITY DEFINER` sempit yang memeriksa staff aktif. Service role tidak digunakan pada browser.

### Policy awal

- `anon`: tidak ada grant langsung pada tabel bisnis. Katalog dipublikasikan melalui view aman `public_catalog` dengan hanya kolom publik dan policy hanya produk aktif/store aktif. Alternatif endpoint server dapat digunakan jika view tidak dapat menjamin kolom dan filter.
- `authenticated`: grant tabel tidak cukup untuk akses. Policy semua tabel admin memeriksa `auth.uid()` memiliki `staff_profiles.status='active'` pada store terkait.
- `service_role`: hanya environment server terproteksi dan webhook. Hindari policy yang membuat key ini lebih mudah bocor; key ini melewati RLS.
- Storage `product-images`: read public untuk media katalog, write staff melalui backend atau policy role aktif.
- Storage `case-evidence`: bucket private, tidak ada list publik. Upload/download lewat route yang memverifikasi token order/staf dan menerbitkan signed URL singkat.

## 5. Operasi atomik dan batas server

1. `create_order`: validasi quote serta expiry, ambil harga dan pajak dari database, lock inventory, verifikasi stok tersedia, simpan snapshot, buat order, item, reservasi, dan audit dalam transaksi singkat. Idempotency key mengembalikan hasil order yang sama.
2. Setelah commit, server membuat transaksi provider. Jika provider timeout, order berada pada status rekonsiliasi/pending dan reservation tetap hingga batas; sistem melakukan query provider sebelum mengulang atau melepas stok.
3. `confirm_payment`: verifikasi webhook di server, simpan event idempoten, lock payment/order/reservation, validasi nominal/currency/reference/status, konsumsi reservasi dan set paid dalam satu transaksi.
4. `expire_reservations`: setelah 24 jam, query provider di luar transaksi bila status meragukan. Dengan status unpaid terverifikasi, lock dan expire. Jika sudah paid atau belum dapat dipastikan, jangan melepas stok; masuk antrean rekonsiliasi.
5. Cancel unpaid memeriksa provider. Lepas reservasi hanya setelah provider memastikan transaksi tidak sukses dan sesi pembayaran tak dapat digunakan. Bila callback sukses berlomba, unique/idempotent transition menolak pelepasan stok yang sudah consumed.
6. Refund dan penyesuaian stok dilakukan melalui RPC yang mengunci payment/order/inventory. Selalu simpan audit dengan transaksi yang sama.

Tidak boleh ada input browser yang menentukan harga, pajak, ongkir final, status pembayaran, status staff, hasil refund, atau jumlah stok tanpa validasi server.

## 6. Indeks dan constraint minimum

- Unique: slug kategori/produk per store, SKU per store, provider order reference, provider transaction reference, order idempotency key per store, access token hash, satu payment awal per order, satu shipment per order.
- Lookup: products `(store_id, publication_status, slug)`, product categories `(category_id, product_id)`, inventory `(store_id, active)`, reservations `(inventory_item_id, status, expires_at)`, orders `(store_id, created_at desc)` dan `(store_id, status, created_at desc)`, cases `(order_id, status)`, shipments `(tracking_number)`.
- Check: nominal dan kuantitas non-negatif, quantity order/reservasi satu, enum status, expiry setelah reservation time, ukuran paket positif ketika terisi, harga dalam IDR.
- FK komposit `store_id` dipakai pada relasi untuk mencegah hubungan lintas toko.
- `updated_at` dan validasi parent/category menggunakan trigger sederhana; hindari trigger menyembunyikan alur bisnis besar.

## 7. Migration sequence

1. Extension/enum/fungsi timestamp dan tabel stores/staff.
2. Kategori, produk, variant, individual listing, media.
3. Inventory dan adjustment.
4. Orders/items, reservations, payment/events, pembatalan.
5. Shipments, cases/messages/evidence, refunds, audit.
6. RLS, grants, view katalog, policy storage, fungsi server.
7. Seed kategori dan katalog hanya setelah harga, listing, ukuran, stok, foto, data perawatan serta detail pajak dilengkapi. Jangan seed harga estimasi sebagai harga jual aktif.

## 8. Pertanyaan untuk persetujuan schema

1. Apakah staf memang memerlukan hak yang sama termasuk persetujuan dan pencatatan refund, sesuai keputusan sebelumnya? Rancangan ini mengikuti hak setara.
2. Apakah metadata alamat boleh disimpan plain dalam database yang hanya dapat dibaca server/admin, atau perlu enkripsi field pada lapisan aplikasi? Rekomendasi awal: batasi akses, minimalkan salinan, enkripsi transport/storage provider; field-level encryption menambah beban pencarian, key rotation, dan operasional.
3. Untuk masa simpan bukti komplain, tentukan periode sebelum produksi. Rancangan tidak menetapkan retensi otomatis tanpa keputusan pemilik dan kebutuhan hukum.
4. Tarif pajak final dan dasar PPN harus ditetapkan sebelum mengaktifkan checkout.
5. Model individual listing eksplisit memakai tabel `individual_listings` agar satu jenis tanaman dapat punya banyak listing unik. Ini adalah detail implementasi yang dipilih untuk mendukung keputusan katalog campuran.

Setelah review schema dan keputusan terbuka, langkah berikut adalah memecahnya menjadi SQL migrations dan policy yang dapat diuji sebelum diterapkan ke Supabase.
