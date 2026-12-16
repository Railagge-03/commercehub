# PROJECT DISCOVERY: COMMERCEHUB

Bertindaklah sebagai Senior Product Manager, E-Commerce Consultant, Business Analyst, Software Architect, dan Senior Full-Stack Engineer.

Saya ingin mengembangkan sebuah platform e-commerce bernama CommerceHub.

## 1. PRODUCT OVERVIEW

CommerceHub adalah platform e-commerce yang menyediakan storefront untuk pelanggan dan dashboard untuk pemilik toko.

Target pasar:
- UMKM.
- Toko retail.
- Distributor.
- Pemilik brand.
- Bisnis yang ingin memiliki toko online sendiri.

Untuk tahap pertama, prioritaskan single-vendor e-commerce.

Rancang arsitektur yang memungkinkan pengembangan menjadi multi-vendor marketplace pada masa depan tanpa membangun ulang seluruh sistem.

## 2. PRODUCT OBJECTIVES

Produk harus:
- Mempermudah bisnis menjual produk secara online.
- Memberikan pengalaman belanja yang baik.
- Mempermudah pengelolaan pesanan.
- Mengintegrasikan pembayaran digital.
- Menyediakan analitik penjualan.
- Memiliki arsitektur yang aman dan scalable.

## 3. CORE FEATURES

Analisis dan rancang:

1. Authentication & Authorization.
2. Storefront Management.
3. Product Management.
4. Product Categories.
5. Product Variants.
6. SKU Management.
7. Shopping Cart.
8. Checkout.
9. Address Management.
10. Order Management.
11. Payment Integration.
12. Shipping Integration.
13. Order Tracking.
14. Customer Management.
15. Promotion and Voucher.
16. Product Reviews.
17. Seller Dashboard.
18. Sales Analytics.
19. Notification System.

## 4. E-COMMERCE BUSINESS LOGIC

Rancang secara mendalam:

- Cart calculation.
- Product pricing.
- Discount calculation.
- Voucher validation.
- Tax calculation.
- Shipping fee calculation.
- Stock reservation.
- Checkout transaction.
- Order status transitions.
- Payment verification.
- Refund handling.
- Order cancellation.

Pastikan harga dan total pembayaran dihitung ulang di server.

Jangan mempercayai nominal pembayaran yang dikirim oleh frontend.

Rancang sistem agar payment webhook aman, idempotent, dan tidak menyebabkan transaksi ganda.

## 5. PAYMENT AND SHIPPING

Pertimbangkan integrasi:

- Midtrans untuk pembayaran.
- Provider logistik Indonesia untuk pengiriman.
- Webhook untuk konfirmasi pembayaran.
- Shipping cost estimation.
- Shipment tracking.

Gunakan sandbox untuk pengujian.

Jangan menyimpan API secret di frontend atau repository.

Jika API provider belum tersedia, gunakan adapter dan mock service yang jelas, bukan integrasi palsu yang diklaim sudah berfungsi.

## 6. CUSTOMER EXPERIENCE

Rancang alur:

1. Mengunjungi storefront.
2. Menjelajahi katalog.
3. Melihat detail produk.
4. Memilih variasi.
5. Menambahkan produk ke keranjang.
6. Checkout.
7. Memilih alamat.
8. Memilih pengiriman.
9. Melakukan pembayaran.
10. Memantau status pesanan.
11. Memberikan ulasan.

## 7. SELLER DASHBOARD

Dashboard harus menyediakan:

- Total revenue.
- Total orders.
- Pending orders.
- Completed orders.
- Best-selling products.
- Inventory overview.
- Customer analytics.
- Sales trends.
- Conversion metrics.

## 8. TECHNICAL DIRECTION

Stack awal:

- Next.js.
- TypeScript.
- Tailwind CSS.
- shadcn/ui.
- Supabase.
- PostgreSQL.
- Supabase Auth.
- Supabase Storage.
- Zod.
- Recharts.

Evaluasi kebutuhan tambahan berdasarkan hasil discovery.

## 9. ENGINEERING REQUIREMENTS

Analisis:

- Database architecture.
- Product variant modeling.
- Inventory consistency.
- Checkout transaction integrity.
- Payment webhook verification.
- Idempotency.
- RLS policies.
- RBAC.
- Server-side validation.
- API security.
- Rate limiting.
- Audit logs.
- Error handling.
- Caching strategy.
- Performance optimization.

Gunakan mata uang IDR sebagai default.

Perhatikan format alamat, nomor telepon, dan kebutuhan transaksi bisnis di Indonesia.

## 10. UI/UX DESIGN

Rancang:

- Homepage.
- Product Listing.
- Product Detail.
- Shopping Cart.
- Checkout.
- Customer Profile.
- Order History.
- Order Tracking.
- Seller Dashboard.
- Product Management.
- Order Management.
- Promotion Management.
- Analytics Dashboard.

Gunakan pendekatan modern e-commerce dengan fokus pada conversion-oriented design.

## 11. EXPECTED DELIVERABLES

Sebelum implementasi, hasilkan:

1. Product Requirement Document.
2. Market Analysis.
3. User Personas.
4. Functional Requirements.
5. Non-Functional Requirements.
6. User Journey.
7. Use Case Diagram.
8. ERD.
9. Database Schema.
10. API Specification.
11. Payment Architecture.
12. Shipping Architecture.
13. UI/UX Page Structure.
14. Security Strategy.
15. MVP Scope.
16. Development Roadmap.
17. Testing Strategy.
18. Deployment Strategy.

## 12. WORKING RULES

- Jangan langsung coding.
- Lakukan discovery terlebih dahulu.
- Identifikasi risiko bisnis dan teknis.
- Jangan mengimplementasikan fitur yang belum memiliki kebutuhan jelas.
- Prioritaskan keamanan transaksi.
- Bedakan MVP dengan fitur lanjutan.
- Hindari overengineering.
- Jelaskan trade-off dari setiap keputusan teknis.

Mulailah dengan menganalisis kelayakan produk, target pasar, kebutuhan pengguna, dan batasan teknis.

Hasil akhirnya harus berupa blueprint e-commerce yang dapat digunakan sebagai dasar implementasi.
