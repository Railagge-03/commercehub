# Katalog publik

Tanggal: 2026-12-16

## Isi

- 35 produk dari `Tanaman.md` (nama + nama ilmiah + kategori) di-seed sebagai katalog `active`. Harga dan stok TIDAK di-seed.
- Empat kategori: Indoor, Outdoor, Hias Daun, Gantung.
- 10 foto dari `Foto Tanaman/` disalin ke `public/foto-tanaman/<slug>.jpeg` sesuai nama yang cocok.

## Akses

Anonim tidak punya akses langsung tabel. Katalog dibaca lewat dua fungsi `security definer`:

- `public_catalog()`: daftar produk aktif + kategori + perawatan + `in_stock` + `inventory_item_id` (tanpa harga).
- `public_product(slug)`: detail satu produk.

Harga sengaja tidak diekspos (belum disetujui). Ketersediaan dihitung dari `on_hand` dikurangi reservasi aktif.

## Halaman

- `/katalog`: daftar dengan pencarian dan filter kategori.
- `/produk/[slug]`: detail, perawatan, tombol Beli ke `/checkout?item=<inventory_item_id>` aktif hanya bila stok ada.
- Foto memakai `next/image`; produk tanpa foto menampilkan blok kosong, bukan gambar palsu.

## Verifikasi

- `run-local.py`: migration katalog + seed diterapkan.
- `run-integration.py`: anon membaca 35 produk tanpa field harga, detail per slug, halaman `/katalog` dan `/produk/monstera-deliciosa` merender.
- lint, typecheck, build lulus.

## Batas

- Belum ada varian/inventori untuk produk seed, jadi semua tampil "Belum tersedia" sampai stok diisi admin. Tanpa stok, tombol Beli nonaktif.
- Harga tidak tampil; butuh keputusan harga jual sebelum ditampilkan.
- 25 dari 35 produk belum punya foto.
