# Alur Aplikasi ApoteKita (Application Flow)

Dokumen ini menjelaskan alur lengkap aplikasi **ApoteKita** berdasarkan struktur kode di `lib/`, mencakup inisialisasi sistem, autentikasi multi-role, alur belanja & pesanan, konsultasi & validasi resep, hingga operasional dashboard untuk Apoteker, Pegawai, dan Admin.

---

## 1. Inisialisasi & Entry Point (`main.dart` & `AuthGate`)

1. **`main.dart`** menjalankan `WidgetsFlutterBinding.ensureInitialized()`.
2. Untuk platform mobile (non-Web), orientasi dikunci ke *portrait* dan status bar diatur transparan.
3. Aplikasi menginisialisasi **Firebase** (`Firebase.initializeApp`) dan menjalankan *seeding*/sinkronisasi awal ke Cloud Firestore (dengan fallback jika offline):
   - `MedicineService().seedIfEmpty()`
   - `ArticleService().seedIfEmpty()`
   - `InteractionService().seedIfEmpty()`
   - `AuthService().syncUsersFromFirestore()`
   - `OrderService().seedIfEmpty()`
   - `ConsultationService().seedIfEmpty()`
4. `MaterialApp` (`ApoteKitaApp`) menggunakan **`AuthGate`** (`lib/app/auth_gate.dart`) sebagai `home` untuk memantau status autentikasi secara reaktif melalui `AuthService` (`ListenableBuilder`) dan `FirebaseAuth.instance.authStateChanges()` (`StreamBuilder`).

```mermaid
flowchart TD
    A["App Start (main.dart)"] --> B["Init Firebase & Seed Firestore Services"]
    B --> C["AuthGate (home)"]
    C --> D{"AuthService.isLoggedIn?"}
    D -- "Ya" --> E{"Cek UserRole"}
    D -- "Tidak" --> F{"Firebase authStateChanges?"}
    F -- "Waiting" --> G["SplashScreenWrapper"]
    F -- "Ada User" --> H["syncFromFirebaseUser()"] --> E
    F -- "Kosong" --> I["LoginScreen"]
    E -- "user" --> J["HomeScreen (Pelanggan)"]
    E -- "apoteker" --> K["ApotekerDashboardScreen"]
    E -- "pegawai" --> L["PegawaiDashboardScreen"]
    E -- "admin" --> M["AdminDashboardScreen"]
```

---

## 2. Alur Autentikasi & Multi-Role

### A. Login (`lib/screens/auth/login_screen.dart`)
Pengguna dapat masuk melalui beberapa metode:
- **Email & Password** (`AuthService.login`)
- **Login Cepat Demo Role** (`_fillDemoRole`, mengisi email & password default `123456` untuk pengujian peran)
- **Google Sign-In** (`AuthService.signInWithGoogle`)
- **Nomor HP / OTP** (`PhoneAuthBottomSheet`)

Setelah login berhasil, role pengguna (`UserRole`) dipetakan melalui `AppRoutes.dashboardForRole(role)`:
| Role (`UserRole`) | Rute Tujuan | Screen |
| :--- | :--- | :--- |
| `user` | `/home` (`AppRoutes.home`) | `HomeScreen` |
| `apoteker` | `/apoteker-dashboard` (`AppRoutes.apotekerDashboard`) | `ApotekerDashboardScreen` |
| `pegawai` | `/pegawai-dashboard` (`AppRoutes.pegawaiDashboard`) | `PegawaiDashboardScreen` |
| `admin` | `/admin-dashboard` (`AppRoutes.adminDashboard`) | `AdminDashboardScreen` |

### B. Registrasi, Lupa Password, & Ubah Password
- **Daftar Akun (`/register` -> `RegisterScreen`):** Membuat akun baru dengan role default `UserRole.user`.
- **Lupa Password (`/forgot-password` -> `ForgotPasswordScreen`):** Mengirim tautan/proses reset kata sandi.
- **Ubah Password (`/change-password` -> `ChangePasswordScreen`):** Dapat diakses dari menu Profil pengguna yang sudah login.

### C. Logout (`AuthService.logout`)
Saat keluar akun:
1. `GoogleSignIn.instance.signOut()` dan `_firebaseAuth?.signOut()` dipanggil.
2. `_currentUser` di-reset ke `null`.
3. Seluruh sesi layanan dibersihkan agar data tidak bocor antar akun:
   - `CartService().setUserAndSync(null)`
   - `OrderService().setUserSession(userId: null)`
   - `ConsultationService().setUserSession(userId: null)`
   - `NotificationService().setUserSession(null)`
4. `notifyListeners()` dipanggil dan navigasi diarahkan ke `/login` (`AppRoutes.login`).

---

## 3. Alur Pengguna / Pelanggan (`HomeScreen`)

`HomeScreen` (`lib/screens/user/home_screen.dart`) memiliki **5 tab utama** pada `CurvedFooterBar`:

1. **Beranda (`_BerandaTab`):**
   - Header sapaan, pencarian cepat, dan ikon lonceng notifikasi (`/notifications` -> `NotificationsScreen`) serta keranjang (`/cart` -> `CartScreen`).
   - *Quick Categories* (Vitamin, Obat Flu, Obat Demam, Suplemen, dll.) yang mengarah ke `/catalog` (`CatalogScreen`) dengan filter kategori.
   - Daftar obat populer -> klik obat membuka `/medicine-detail` (`MedicineDetailScreen`).
   - Akses cepat ke **Cek Interaksi Obat** (`/drug-interaction` -> `DrugInteractionScreen`) dan **Edukasi Kesehatan** (`/education` -> `EducationScreen` & `/article-detail` -> `ArticleDetailScreen`).
2. **Katalog (`CatalogScreen`):**
   - Menjelajahi seluruh daftar obat, mencari berdasarkan nama/kategori, melihat detail obat (`MedicineDetailScreen`), dan menambahkan obat ke keranjang (`CartService`).
3. **Pesanan (`OrdersScreen`):**
   - Memantau daftar pesanan milik pengguna yang sedang login.
   - Klik pesanan membuka `/order-detail` (`OrderDetailScreen`) untuk melihat status, rincian item, dan mengunduh struk PDF (`ReceiptPdfService`).
4. **Konsultasi (`UserConsultationTab`):**
   - Terdiri dari 2 sub-tab: **Chat Apoteker** dan **Validasi Resep** (detail pada Bagian 5).
5. **Profil (`_ProfilTab`):**
   - Menampilkan informasi akun, pengaturan **Riwayat Alergi Obat** (tersimpan di `User.allergies` dan dipakai saat checkout), **FAQ**, **Ubah Password** (`/change-password`), dan **Keluar** (`_showLogoutDialog`).

---

## 4. Alur Pembelian, Checkout, & Siklus Pesanan

```mermaid
flowchart LR
    A["Katalog / Detail Obat"] --> B["Tambah ke Keranjang (CartScreen)"]
    B --> C["CheckoutScreen"]
    C --> D{"Cek Alergi Obat (AllergyChecker)"}
    D -- "Ada Kecocokan Alergi" --> E["Dialog Peringatan Alergi"]
    E -- "Batal" --> C
    E -- "Tetap Lanjut" --> F["Bottom Sheet Konfirmasi + SwipeToConfirm"]
    D -- "Aman" --> F
    F --> G["OrderService: Buat Pesanan"]
    G --> H["OrderSuccessScreen"]
    H --> I["OrderDetailScreen / OrdersScreen"]
```

### Detail Langkah Checkout (`lib/screens/user/checkout_screen.dart`):
1. Pengguna membuka **Keranjang** (`/cart` -> `CartScreen`), mengatur jumlah item, lalu menuju **Checkout** (`/checkout` -> `CheckoutScreen`).
2. Pengguna memilih **Metode Pengambilan (`PickupMethod`)**:
   - `pickup` (**Ambil di Apotek**, ongkos kirim `Rp0`)
   - `delivery` (**Pengiriman ke Alamat**, ongkos kirim `Rp10.000`, wajib mengisi form alamat)
3. Pengguna memilih **Metode Pembayaran (`PaymentMethod`)**:
   - `bankTransfer` (Transfer Bank BCA)
   - `eWallet` (GoPay, OVO, DANA, ShopeePay)
   - `payAtPharmacy` (Bayar di Apotek — Tunai/QRIS)
4. Sistem menjalankan **`AllergyChecker.checkCart(...)`** membandingkan isi keranjang dengan `user.allergies`. Jika ada kecocokan, muncul dialog **Peringatan Alergi** sebelum melanjutkan.
5. Pengguna menggeser **`SwipeToConfirm`** pada *bottom sheet* konfirmasi pesanan -> pesanan dibuat dan diarahkan ke `/order-success` (`OrderSuccessScreen`).

### Siklus Status Pesanan (`OrderStatus`) & Pembayaran (`PaymentStatus`):
- **Status Pembayaran:** `pending` (*Menunggu Pembayaran*) -> `paid` (*Lunas*) / `failed` (*Gagal*).
- **Status Pesanan:**
  - `pending` (*Menunggu Pembayaran*)
  - `processing` (*Diproses* oleh apotek)
  - `ready` (*Siap Diambil* — khusus `PickupMethod.pickup`)
  - `shipping` (*Sedang Dikirim* — khusus `PickupMethod.delivery`)
  - `completed` (*Selesai*)
  - `cancelled` (*Dibatalkan*)

---

## 5. Alur Konsultasi & Validasi Resep

Fitur ini menghubungkan langsung **`UserConsultationTab`** (Pelanggan) dengan **`ApotekerDashboardScreen`** (Apoteker) melalui `ConsultationService`:

```mermaid
flowchart LR
    U["Pelanggan (UserConsultationTab)"] -- "1. Buat Topik & Kirim Pesan" --> C["Thread Konsultasi"]
    C -- "2. Dibalas Apoteker" --> A["Apoteker (_ApotekerResepChatTab)"]
    U2["Pelanggan Upload Resep (Foto + Nama Dokter/Klinik)"] -- "Status: pending" --> R["PrescriptionRequest"]
    R -- "Validasi (Approve/Reject + Catatan)" --> A
    A -- "Status: approved" --> K["Pelanggan Masukkan Obat Resep ke Keranjang"]
```

1. **Chat Konsultasi:** Pelanggan memulai topik konsultasi baru (`_showNewChatSheet`), lalu mengirim pesan. Apoteker melihat dan membalas chat dari tab **Resep & Chat**.
2. **Validasi Resep (`PrescriptionRequest`):**
   - Pelanggan mengunggah permintaan resep (nama dokter, klinik, catatan, obat yang diminta, serta foto resep). Status awal: `PrescriptionStatus.pending` (*Menunggu Validasi*).
   - Apoteker meninjau resep, dapat menyesuaikan daftar obat yang disetujui (`approvedMedicineIds`), menambahkan catatan apoteker (`pharmacistNote`), lalu mengubah status menjadi `approved` (*Disetujui Apoteker*) atau `rejected` (*Ditolak*).
   - Jika disetujui, pelanggan dapat langsung memasukkan obat resep ke keranjang dan melanjutkan ke checkout.

---

## 6. Alur Dashboard Staf & Admin

### A. Dashboard Apoteker (`ApotekerDashboardScreen`)
Memiliki 4 tab:
1. **Dashboard (`_ApotekerHomeTab`):** Ringkasan operasional, statistik resep/konsultasi, dan pintasan cepat.
2. **Resep & Chat (`_ApotekerResepChatTab`):** Validasi resep masuk (`pending`/`approved`/`rejected`) dan membalas chat konsultasi pelanggan.
3. **Pesanan & Stok (`_ApotekerOrdersStockTab`):** Memantau pesanan masuk dan stok obat.
4. **Profil (`_ApotekerProfileTab`):** Informasi akun apoteker dan tombol **Keluar Akun**.

### B. Dashboard Pegawai (`PegawaiDashboardScreen`)
Memiliki 4 tab untuk operasional harian & kasir:
1. **Operasional (`_PegawaiOverviewTab`):** Ringkasan tugas harian apotek.
2. **Pesanan (`_PegawaiOrdersTab`):** Verifikasi pembayaran, memproses pengemasan/pengiriman, dan pembaruan status pesanan pelanggan.
3. **Stok Gudang (`_PegawaiInventoryTab`):** Pemantauan dan restock stok obat gudang.
4. **Profil (`_PegawaiProfileTab`):** Informasi akun pegawai dan tombol **Keluar Akun**.

### C. Dashboard Admin (`AdminDashboardScreen`)
Memiliki 5 tab manajemen penuh:
1. **Laporan (`_AdminReportTab`):** Ringkasan manajemen, laporan pendapatan lunas, sinkronisasi Firestore, dan tombol keluar admin.
2. **Data Obat (`_AdminMedicineCrudTab`):** CRUD lengkap data obat (Tambah, Edit, Hapus) yang tersinkron ke katalog pengguna.
3. **Transaksi (`_AdminTransactionsTab`):** Manajemen dan pemantauan seluruh transaksi apotek.
4. **Pengguna (`_AdminUsersManagementTab`):** Manajemen daftar akun pengguna dan pengaturan peran (`user`, `pegawai`, `apoteker`, `admin`).
5. **Konten (`AdminContentTab`):** CRUD **Artikel Edukasi** (`articles`) dan data **Interaksi Obat** (`drug_interactions`).

---

## 7. Daftar Rute Terpusat (`lib/app/routes.dart`)

| Kategori | Konstanta Rute | Path |
| :--- | :--- | :--- |
| **Auth** | `AppRoutes.splash` | `/` |
| | `AppRoutes.login` | `/login` |
| | `AppRoutes.register` | `/register` |
| | `AppRoutes.forgotPassword` | `/forgot-password` |
| | `AppRoutes.changePassword` | `/change-password` |
| **Dashboard** | `AppRoutes.home` | `/home` |
| | `AppRoutes.apotekerDashboard` | `/apoteker-dashboard` |
| | `AppRoutes.pegawaiDashboard` | `/pegawai-dashboard` |
| | `AppRoutes.adminDashboard` | `/admin-dashboard` |
| **Katalog & Edukasi** | `AppRoutes.catalog` | `/catalog` |
| | `AppRoutes.medicineDetail` | `/medicine-detail` |
| | `AppRoutes.drugInteraction` | `/drug-interaction` |
| | `AppRoutes.education` | `/education` |
| | `AppRoutes.articleDetail` | `/article-detail` |
| **Transaksi & Notifikasi** | `AppRoutes.cart` | `/cart` |
| | `AppRoutes.checkout` | `/checkout` |
| | `AppRoutes.orderSuccess` | `/order-success` |
| | `AppRoutes.orders` | `/orders` |
| | `AppRoutes.orderDetail` | `/order-detail` |
| | `AppRoutes.notifications` | `/notifications` |
