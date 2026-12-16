# Admin: varian & stok

Tanggal: 2026-12-16

## Isi

- RPC `admin_create_variant(product, sku, name, pot_color, price, weight, l, w, h, on_hand)` server-only: buat SKU + varian + inventori dalam satu transaksi. Menolak produk non-`variant_pack`, SKU duplikat, dan ukuran paket tidak lengkap.
- `/api/admin/variant`: verifikasi staf aktif (Bearer token atau cookie), cek produk milik toko staf, lalu panggil RPC lewat service role.
- `/admin/produk`: form tambah varian + stok. Link dari `/admin`.

## Verifikasi

- `run-local.py`: RPC membuat varian+stok, menolak produk individual, SKU duplikat, ukuran paket kosong; produk seed jadi "tersedia" setelah stok dibuat.
- `run-integration.py`: tanpa login 401, staf buat varian 201, stok tersimpan 3.

## Batas

- Harga diisi saat membuat varian (database mewajibkan `price_idr`), tetapi katalog publik tetap menyembunyikan harga sesuai keputusan sebelumnya.
- Hanya tipe `variant_pack`; listing individual belum punya form admin.
- Belum ada edit/hapus varian atau perubahan stok dari UI (pakai RPC stok terpisah nanti).
