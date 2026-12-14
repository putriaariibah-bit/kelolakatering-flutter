# KelolaKatering — Aplikasi Pencatatan Pesanan Katering Multi-Role (Mobile & Web)

Aplikasi pencatatan pesanan, nota, pembayaran, dan rekap pendapatan untuk usaha katering, lintas platform (**Mobile & Web**) dari satu basis kode **Flutter** dengan backend **Firebase Spark** (Authentication, Cloud Firestore, dan Firebase Hosting). Proyek individu mata kuliah **Mobile and Web Application Development** (Program Studi Sistem Informasi, UNISBANK).

- **Demo Web Publik (Firebase Hosting):** https://mustika-ayu-catering.web.app
- **Repository GitHub:** https://github.com/putriaariibah-bit/kelolakatering-flutter
- **Status Verifikasi:** Flutter `3.47.7` (Dart `3.13.5`), `firebase_core` `5.1.0`, `firebase_auth` `7.0.1`, `cloud_firestore` `7.1.0` — `flutter test` lulus (82 unit + widget test) dan `flutter build web --release` berhasil dideploy ke Firebase Hosting.

| | |
|---|---|
| Nama | Putria Tri Ariibah |
| NIM | 23.01.55.0011 |
| Program Studi | Sistem Informasi, Fakultas Teknologi Informasi dan Industri |
| Universitas | Universitas Stikubank (UNISBANK) Semarang |

---

## 1. Masalah & Solusi

Banyak usaha katering kecil menerima pesanan lewat WhatsApp lalu mencatatnya di nota kertas tulisan tangan. Akibatnya total tagihan bisa salah hitung, perubahan pesanan hanya berupa coretan, status pembayaran (belum bayar, DP, lunas) sering tidak tertulis, dan pendapatan bulanan baru diketahui setelah nota dijumlahkan manual. **KelolaKatering** memindahkan pencatatan itu ke aplikasi: total dihitung otomatis, setiap perubahan tercatat, status pembayaran wajib ada, nota dibuat dari data pesanan, dan rekap bulanan tersedia kapan saja. Satu aplikasi dapat dipakai banyak usaha katering dengan data yang terpisah, dengan tiga peran:

| Peran (`akun.peran` / `admin`) | Antarmuka | Fitur Utama |
|---|---|---|
| **Pemilik** (`pemilik`) | `HomeShell` (3 tab) + Profil Usaha | **Dashboard** (ringkasan belum diterima bulan ini, jumlah Belum bayar/DP/Lunas, kiriman hari ini, pesanan terbaru), **Daftar Pesanan** (cari, saringan pil status & dikirim hari ini, tombol Catat Bayar/Lihat Nota/Detail), **Rekap Bulanan** (total pendapatan tanpa ongkir, jumlah per status, sisa tagihan), **Form Pesanan** dua mode (tambah & ubah, total otomatis), **Detail** (pembayaran, riwayat perubahan, hapus dengan konfirmasi), **Nota** (simpan PNG & bagikan), **Profil Usaha** (nama, alamat, WA, logo) dan **Kelola Karyawan** (undang lewat email, keluarkan). |
| **Karyawan** (`karyawan`) | `HomeShell` (2 tab) | Diundang pemilik lewat email. **Dashboard**, **Daftar Pesanan**, **Form Pesanan**, **Detail**, **Catat Pembayaran**, dan **Nota**. Tidak dapat menghapus pesanan, membuka Rekap, mengubah Profil Usaha, atau mengelola karyawan. |
| **Super Admin** (dokumen `admin/{uid}`) | **Panel Super Admin** | Melihat semua usaha yang terdaftar (jumlah usaha & yang aktif) dan menonaktifkan/mengaktifkan usaha dengan konfirmasi. Usaha nonaktif tidak dapat dibuka pemilik maupun karyawannya. |

---

## 2. Arsitektur, Skema Data, & Keamanan

### Tech Stack (Paket Gratis Firebase Spark)
- **Frontend:** Flutter `3.47.7` (Material 3, responsif mobile & web: `NavigationBar` ↔ sidebar pada breakpoint `600 px`, `IndexedStack`, kepala halaman biru bergradasi).
- **Autentikasi:** Firebase Authentication (Email/Password dengan email verifikasi, Lupa kata sandi, dan Google Sign-In).
- **Database:** Cloud Firestore (region `asia-southeast2`), data dibaca *real-time* dengan `snapshots()`.
- **Hosting:** Firebase Hosting (`firebase.json` mengarah ke `build/web` dengan *SPA rewrite* ke `/index.html`). Di Android, versi web dirender dengan CPU (`web/flutter_bootstrap.js`) agar huruf tidak hilang pada GPU tertentu.
- **Paket lain:** `gal` (simpan nota ke Galeri), `share_plus` (menu berbagi), `image_picker` (logo usaha).

### Koleksi Cloud Firestore
1. **`usaha/{usahaId}`** — profil usaha (`nama`, `alamat`, `whatsapp`, `logo` base64, `aktif`, `diperbarui`). `usahaId` = UID pemilik.
2. **`usaha/{usahaId}/pelanggan/{id}`** — pelanggan (`nama`).
3. **`usaha/{usahaId}/pesanan/{id}`** — transaksi pesanan (`pelangganId`, `namaPelanggan`, `tanggalNota`, `jenisPesanan`, array `rincian` [tanggal kirim, nama menu, porsi, harga], `ongkosKirim`, `pembayaran`, total & `statusPembayaran`, `dibuatPada`, `diubahPada`).
4. **`usaha/{usahaId}/pesanan/{id}/riwayat/{id}`** — riwayat perubahan (`waktu`, `bagian`, `nilaiLama`, `nilaiBaru`).
5. **`usaha/{usahaId}/anggota/{uid}`** — karyawan yang sudah bergabung (`email`, `peran`, `bergabung`).
6. **`akun/{uid}`** — usaha yang diikuti akun (`usahaId`) dan perannya (`pemilik` / `karyawan`).
7. **`undangan/{email}`** — undangan karyawan yang belum diterima (`usahaId`, `namaUsaha`, `peran`).
8. **`admin/{uid}`** — penanda Super Admin (hanya dibuat manual di Console).

Rekap bulanan tidak disimpan; aplikasi menghitungnya dari dokumen pesanan menurut tanggal nota.

### Keamanan Multi-Role (RBAC 3 Lapis)
1. **UI (`GerbangAkun` → `GerbangProfil` → `HomeShell`):** menentukan peran saat masuk (akun lama, undangan, atau pemilik baru), menyembunyikan tab Rekap, tombol Hapus Pesanan, dan Profil Usaha untuk karyawan, serta menampilkan "Usaha ini dinonaktifkan" bila usaha dinonaktifkan.
2. **Layanan (`Repositori`):** `RepositoriFirestore` dan `RepositoriMemori` memeriksa peran sebelum menulis (`OperasiDitolak` bila karyawan menghapus pesanan atau mengelola karyawan, atau bukan Super Admin mengubah status usaha).
3. **Server (`firestore.rules`):** setiap akun hanya dapat membaca/menulis usaha miliknya atau usaha tempat ia terdaftar sebagai karyawan; hanya pemilik yang boleh menghapus pesanan; karyawan bergabung hanya lewat undangan untuk email terverifikasinya; field `aktif` hanya dapat diubah Super Admin; dan mencegah ***privilege escalation*** (akun tidak dapat menjadikan dirinya pemilik usaha lain atau Super Admin).

---

## 3. Cara Menjalankan Lokal

### Prasyarat
- Flutter SDK (`>= 3.47`, Dart `^3.13`)
- Browser Google Chrome (untuk uji web lokal)
- Node.js + Firebase CLI (`npm install -g firebase-tools`) untuk deploy

### Langkah Menjalankan
1. Unduh dependensi:
   ```bash
   flutter pub get
   ```
2. Hubungkan konfigurasi proyek Firebase Anda pada `lib/firebase_options.dart`, aktifkan **Authentication → Email/Password** dan **Google**, buat database **Cloud Firestore `(default)`**, lalu *publish* aturan dari `firestore.rules`.
3. Jalankan aplikasi:
   ```bash
   flutter run -d chrome                        # di Chrome
   flutter run -d web-server --web-port 8080    # buka http://localhost:8080
   flutter run                                  # ponsel Android yang terhubung
   ```
4. Jalankan pemeriksaan kualitas kode dan seluruh pengujian otomatis:
   ```bash
   flutter analyze
   flutter test
   ```

---

## 4. Panduan Penggunaan & Aktivasi Akun Super Admin

### A. Alur Pemilik
1. Buka https://mustika-ayu-catering.web.app → **Buat Akun** (email valid + kata sandi minimal 6 karakter, lalu verifikasi email) atau **Masuk dengan Google**.
2. Akun baru otomatis menjadi **pemilik** usahanya sendiri dan diminta mengisi **Profil Usaha** (nama wajib; alamat, WA, dan logo boleh kosong).
3. Tekan **Tambah Pesanan** → pilih/tambah pelanggan, isi tanggal nota, jenis pesanan, rincian menu, ongkos kirim, dan pembayaran → **Simpan**. Total dan status pembayaran dihitung otomatis.
4. Di **Daftar Pesanan**, cari atau saring pesanan, lalu gunakan **Catat Bayar**, **Lihat Nota** (simpan/bagikan nota ke WhatsApp), atau **Detail** (ubah, riwayat perubahan, hapus dengan konfirmasi).
5. Buka **Rekap** untuk pendapatan per bulan.

### B. Mengundang Karyawan
1. Pemilik membuka **Profil Usaha → Kelola Karyawan**, mengisi email karyawan, lalu menekan **Undang**. Aplikasi tidak mengirim email; beri tahu karyawan lewat WhatsApp.
2. Karyawan membuka aplikasi, masuk dengan email yang diundang (Google, atau Buat Akun lalu verifikasi email), lalu menekan **Terima** pada layar undangan.
3. Karyawan langsung masuk ke data usaha pemilik tanpa menu Rekap dan tombol Hapus Pesanan. Pemilik dapat mengeluarkan karyawan dari halaman yang sama.

### C. Mengaktifkan Akun Super Admin
Demi mencegah *privilege escalation*, peran Super Admin tidak bisa didapat lewat aplikasi. Untuk menjadikan satu akun sebagai Super Admin:
1. Buka **Firebase Console → Authentication → Users**, salin **User UID** akun tersebut.
2. Buka **Cloud Firestore → + Start collection** → Collection ID `admin` → Document ID = UID tadi → tambahkan satu field, misalnya `nama` (string) → **Save**.
3. *Refresh* aplikasi; tombol **Panel Super Admin** muncul di **Profil Usaha**.

### D. Alur Super Admin
1. Buka **Profil Usaha → Panel Super Admin** untuk melihat semua usaha terdaftar.
2. Geser sakelar sebuah usaha ke nonaktif → konfirmasi **Nonaktifkan**. Usaha milik Super Admin sendiri tidak dapat dinonaktifkan.

---

## 5. Build & Deploy ke Firebase Hosting

```bash
# 1. Pastikan kualitas kode & seluruh test lulus
flutter analyze
flutter test

# 2. Pasang Firebase CLI (sekali saja) & login (--reauth jika token kedaluwarsa / 401)
npm install -g firebase-tools
firebase login --reauth
firebase projects:list

# 3. Hubungkan proyek (.firebaserc) — salin .firebaserc.example atau gunakan:
firebase use --add

# 4. Bangun versi produksi web & publikasikan Hosting + Security Rules
flutter build web --release
firebase deploy --only hosting,firestore:rules
```

Setelah deploy selesai, buka `https://<project-id>.web.app` di jendela **Incognito**, uji login tiap peran, dan tekan **F5 (refresh)** untuk memastikan *SPA rewrite* berjalan tanpa 404.

---

## 6. Struktur Proyek

```text
kelolakatering/
├── firebase.json                     # Konfigurasi Hosting (build/web + SPA rewrite) & Rules
├── firestore.rules                   # Aturan keamanan Cloud Firestore berbasis RBAC
├── .firebaserc.example               # Templat alias project ID Firebase
├── web/flutter_bootstrap.js          # Render CPU di Android agar huruf tidak hilang
├── lib/
│   ├── main.dart                     # Inisialisasi Firebase, tema M3, HomeShell (navigasi)
│   ├── firebase_options.dart         # Konfigurasi koneksi proyek Firebase
│   ├── data/
│   │   ├── repositori.dart           # Kontrak Repositori (akun, profil, pelanggan, pesanan)
│   │   ├── repositori_firestore.dart # Implementasi Cloud Firestore + pemeriksaan peran
│   │   ├── repositori_memori.dart    # Implementasi memori untuk pengujian
│   │   └── berkas_nota.dart          # Gambar nota PNG, simpan ke Galeri & bagikan
│   ├── models/
│   │   ├── akun.dart                 # Peran, Akun, Anggota, Undangan, RingkasanUsaha
│   │   ├── profil_usaha.dart         # Profil usaha (nama, alamat, WA, logo, aktif)
│   │   ├── pesanan.dart              # Pesanan, jenis & status pembayaran
│   │   ├── rincian_menu.dart, ongkos_kirim.dart, pembayaran.dart, pelanggan.dart
│   │   ├── riwayat_perubahan.dart    # Catatan perubahan pesanan
│   │   ├── nota.dart                 # Isi nota yang disusun dari pesanan
│   │   └── aturan_pesanan.dart       # Validasi, perhitungan total, riwayat, rekap bulanan
│   ├── utils/                        # Tema, format Rupiah & tanggal, validasi masuk & profil
│   ├── widgets/                      # Kepala biru, kartu pesanan, nota, badge status, logo
│   └── screens/
│       ├── cek_status_login.dart     # authStateChanges → Masuk / GerbangAkun / GerbangProfil
│       ├── masuk_screen.dart         # Masuk, Lupa kata sandi, Masuk dengan Google
│       ├── buat_akun_screen.dart     # Buat Akun + email verifikasi
│       ├── dashboard_screen.dart     # Dashboard
│       ├── daftar_pesanan_screen.dart# Daftar Pesanan (cari, saringan, aksi cepat)
│       ├── form_pesanan_screen.dart  # Form dua mode (Tambah & Ubah)
│       ├── detail_pesanan_screen.dart# Detail, pembayaran, riwayat, hapus
│       ├── nota_screen.dart          # Nota (simpan & bagikan)
│       ├── rekap_screen.dart         # Rekap Bulanan (khusus pemilik)
│       ├── profil_usaha_screen.dart  # Profil Usaha, Atur kata sandi, Pengaturan
│       ├── karyawan_screen.dart      # Kelola Karyawan (khusus pemilik)
│       └── admin_screen.dart         # Panel Super Admin
└── test/                             # Pengujian otomatis (unit & widget test)
    ├── aturan_pesanan_test.dart      # Validasi, total, status pembayaran, rekap
    ├── masuk_screen_test.dart, buat_akun_test.dart
    ├── form_pesanan_test.dart, detail_pesanan_test.dart, nota_test.dart
    ├── profil_usaha_test.dart
    ├── multi_role_test.dart          # Pemilik, karyawan, undangan, Super Admin, RBAC layanan
    └── ... (uji tampilan & tata letak)
```

---

## 7. Pengujian & Pemecahan Masalah Singkat

### Tabel Uji CRUD & Multi-Role

| No | Kasus uji | Hasil yang diharapkan | Hasil nyata |
|---|---|---|---|
| 1 | Tambah pesanan dengan data valid | Muncul "Pesanan baru berhasil disimpan"; dokumen baru di `usaha/{uid}/pesanan` dengan `dibuatPada` terisi | |
| 2 | Tambah pesanan tanpa rincian menu | Ditolak dengan pesan rincian menu wajib diisi; tidak ada dokumen baru | |
| 3 | Ubah porsi atau harga pesanan | Muncul "Perubahan pesanan disimpan"; total berubah, `dibuatPada` tetap, perubahan tercatat di riwayat | |
| 4 | Catat pembayaran melebihi sisa tagihan | Ditolak dengan pesan nominal melebihi sisa tagihan | |
| 5 | Hapus pesanan lalu tekan Batal | Dialog tertutup; pesanan tetap ada | |
| 6 | Hapus pesanan lalu tekan Hapus | Muncul "Pesanan dihapus"; dokumen dan `riwayat`-nya hilang dari Firestore | |
| 7 | Masuk dengan akun lain | Pesanan milik usaha lain tidak tampil | |
| 8 | Karyawan membuka Detail Pesanan | Tombol Hapus Pesanan dan menu Rekap tidak ada | |
| 9 | Karyawan memaksa hapus pesanan (lewat API) | Ditolak `permission-denied` oleh Security Rules | |
| 10 | Super Admin menonaktifkan usaha | Pemilik dan karyawannya melihat "Usaha ini dinonaktifkan" | |

### Pemecahan Masalah

| Gejala | Solusi Cepat |
|---|---|
| `401 Unauthenticated` saat `firebase projects:list` | Jalankan `firebase login --reauth`. |
| "Akun tidak dapat dimuat" / `permission-denied` setelah masuk | Publish ulang `firestore.rules` (`firebase deploy --only firestore:rules`). |
| `operation-not-allowed` saat Buat Akun / Masuk dengan Google | Aktifkan **Authentication → Sign-in method → Email/Password** dan **Google**. |
| Jendela Google tidak muncul | Izinkan pop-up untuk alamat aplikasi di browser. |
| Karyawan tidak bisa menerima undangan | Verifikasi email dulu (cek folder Spam), lalu tekan **Terima** lagi. |
| Panel Super Admin tidak muncul | Pastikan dokumen `admin/{uid}` ada dan ID-nya sama dengan User UID, lalu *refresh*. |
| Tampilan lama setelah deploy | Muat ulang penuh dengan **Ctrl+Shift+R**. |
| Halaman `404` saat *refresh* di `*.web.app` | Pastikan `firebase.json` memiliki `"rewrites": [{"source": "**", "destination": "/index.html"}]`. |

---

## 8. Tangkapan Layar

Semua gambar ada di folder `docs/screenshots/`. Gambar 1 sampai 8, 10, dan 11 dibuat dari aplikasi dengan **data contoh** (usaha "Dapur Contoh" dan pelanggan fiktif) lewat perintah:

```bash
flutter test --run-skipped test/tangkapan_layar_test.dart
```

### Tampilan Mobile (lebar 375 px)

<table>
  <tr>
    <td align="center" valign="top" width="25%"><b>Masuk</b><br><img src="docs/screenshots/01-masuk-ponsel.png" alt="Masuk" width="200"></td>
    <td align="center" valign="top" width="25%"><b>Dashboard</b><br><img src="docs/screenshots/02-dashboard-ponsel.png" alt="Dashboard Pemilik" width="200"></td>
    <td align="center" valign="top" width="25%"><b>Daftar Pesanan</b><br><img src="docs/screenshots/03-daftar-pesanan-ponsel.png" alt="Daftar Pesanan" width="200"></td>
    <td align="center" valign="top" width="25%"><b>Nota</b><br><img src="docs/screenshots/04-nota-ponsel.png" alt="Nota" width="200"></td>
  </tr>
  <tr>
    <td align="center" valign="top" width="25%"><b>Profil Usaha</b><br><img src="docs/screenshots/10-profil-usaha.png" alt="Profil Usaha (Pemilik)" width="200"></td>
    <td align="center" valign="top" width="25%"><b>Kelola Karyawan</b><br><img src="docs/screenshots/11-kelola-karyawan.png" alt="Kelola Karyawan (Pemilik)" width="200"></td>
    <td align="center" valign="top" width="25%"><b>Super Admin</b><br><img src="docs/screenshots/08-panel-super-admin.png" alt="Panel Super Admin" width="200"></td>
    <td></td>
  </tr>
</table>

### Tampilan Web Responsif (lebar 1280 px, menu samping)

**Dashboard Pemilik**

![Dashboard web](docs/screenshots/05-dashboard-web.png)

**Rekap Bulanan (khusus Pemilik)**

![Rekap web](docs/screenshots/06-rekap-web.png)

**Akun Karyawan: tanpa menu Rekap dan Profil Usaha**

![Karyawan web](docs/screenshots/07-karyawan-web.png)

### Hasil `flutter test`

![flutter test lulus](docs/screenshots/09-flutter-test.png)

---

## Lisensi & Kredit

Disusun oleh **Putria Tri Ariibah (23.01.55.0011)** sebagai proyek individu mata kuliah **Mobile and Web Application Development**, Program Studi Sistem Informasi, Universitas Stikubank (UNISBANK) Semarang. Struktur dokumentasi mengikuti repository acuan [iggbudi/orderruangan](https://github.com/iggbudi/orderruangan).
