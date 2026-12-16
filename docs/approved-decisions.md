# Keputusan operasional yang disetujui

Disetujui pengguna pada 10 Desember 2026. Pengembangan dan pengujian dilanjutkan lokal.

- Pemilik dan staf aktif memiliki hak setara untuk menyetujui serta mencatat refund. Implementasi RPC persetujuan refund masih perlu diselesaikan.
- Alamat dan WhatsApp disimpan dengan akses terbatas server/staf berwenang, tanpa enkripsi tambahan per kolom. Endpoint publik tidak mengembalikan kedua data tersebut.
- Berkas bukti dihapus 90 hari setelah kasus selesai. Retensi catatan transaksi ditentukan terpisah. Ini keputusan produk, bukan hasil verifikasi kewajiban hukum. Worker penghapusan belum diimplementasikan.
- Maksimal 10 berkas bukti per kasus; foto 5 MiB dan video 25 MiB per berkas.
- Pengujian remote dan Midtrans menunggu konfigurasi serta persetujuan terpisah. Tidak ada kredensial yang diminta melalui chat.
