[README_MakmurQ.md](https://github.com/user-attachments/files/36285524/README_MakmurQ.md)
# MakmurQ

**Sistem Informasi Manajemen Persediaan Toko Makmur dengan Metode Economic Order Quantity (EOQ).**

MakmurQ adalah aplikasi berbasis Flutter untuk membantu pengelolaan persediaan barang, pencatatan pembelian dan penjualan, pemantauan stok, serta analisis kebutuhan pemesanan menggunakan metode EOQ. Aplikasi menggunakan SQLite agar data dapat dikelola secara lokal/offline.

## Daftar Isi

- [Fitur Utama](#fitur-utama)
- [Teknologi](#teknologi)
- [Struktur Proyek](#struktur-proyek)
- [Persyaratan](#persyaratan)
- [Instalasi dan Menjalankan Aplikasi](#instalasi-dan-menjalankan-aplikasi)
- [Alur Penggunaan Awal](#alur-penggunaan-awal)
- [Database](#database)
- [Pengujian](#pengujian)
- [Catatan](#catatan)

## Fitur Utama

### 1. Autentikasi dan Pengguna
- Registrasi akun pengelola saat aplikasi pertama kali digunakan.
- Login menggunakan akun yang telah terdaftar.
- Pendaftaran pegawai dan pengelolaan akun berdasarkan hak akses.
- Pembatasan akses untuk beberapa fitur khusus pengelola.

### 2. Dashboard
- Ringkasan informasi persediaan dan aktivitas toko.
- Navigasi utama menuju Beranda, Barang, Pembelian, EOQ, dan Laporan.

### 3. Data Barang
- Menampilkan daftar barang dan detail barang.
- Menambah, mengubah, dan mengelola data barang.
- Menyimpan kode, nama, kategori, satuan, harga, stok, dan batas stok minimum.

### 4. Pembelian dan Pemasok
- Mengelola data pemasok.
- Mencatat transaksi pembelian beserta detail barang.
- Menampilkan daftar dan detail transaksi pembelian.
- Menyediakan komponen pemindaian/peninjauan nota dengan dukungan OCR sesuai platform.

### 5. Penjualan dan Stok
- Mencatat transaksi penjualan.
- Menampilkan daftar dan detail penjualan.
- Memantau stok serta riwayat mutasi persediaan.

### 6. Perhitungan EOQ
- Mengelola parameter dan riwayat perhitungan EOQ.
- Menghitung kuantitas pemesanan ekonomis, biaya pemesanan, biaya penyimpanan, dan total biaya.
- Menampilkan hasil serta rekomendasi perhitungan.
- Mendukung perencanaan kebutuhan persediaan musiman dan ekspor rencana musiman.

Rumus dasar EOQ yang digunakan pada layanan kalkulasi:

\[
Q^* = \sqrt{\frac{2DS}{H}}
\]

Keterangan:
- `D` = jumlah permintaan dalam periode perhitungan.
- `S` = biaya setiap kali pemesanan.
- `H` = biaya penyimpanan per unit dalam periode yang sama.

Pada implementasi aplikasi, biaya penyimpanan dihitung dari harga satuan dikalikan tingkat biaya penyimpanan (`H = C × i`). Kuantitas akhir dipilih dengan membandingkan biaya relevan kandidat bilangan bulat di sekitar hasil EOQ.

### 7. Laporan dan Pengaturan
- Menampilkan laporan dan detail laporan.
- Menyediakan ekspor laporan PDF.
- Menyediakan halaman pengaturan aplikasi.

## Teknologi

| Teknologi/Pustaka | Penggunaan |
|---|---|
| Flutter | Framework antarmuka aplikasi |
| Dart | Bahasa pemrograman |
| SQLite (`sqflite`) | Penyimpanan data lokal |
| `sqflite_common_ffi_web` | Dukungan penyimpanan SQLite pada Web melalui IndexedDB |
| Riverpod (`flutter_riverpod`) | Pengelolaan state dan dependency |
| GoRouter | Navigasi dan pengaturan rute |
| Shared Preferences | Penyimpanan preferensi sederhana |
| Flutter Secure Storage | Penyimpanan data sensitif secara aman sesuai dukungan platform |
| Cryptography | Fungsionalitas kriptografi |
| `fl_chart` | Visualisasi grafik |
| `intl` | Format angka, mata uang, dan tanggal |
| `pdf` | Pembuatan dokumen PDF |
| `image_picker`, `image` | Pemilihan dan pemrosesan gambar |
| Google ML Kit Text Recognition | Pengenalan teks/OCR pada platform yang didukung |
| `file_picker`, `share_plus`, `archive` | Pemilihan file, berbagi, dan pengolahan arsip |

Aplikasi menggunakan font **Poppins** dan aset visual yang berada di direktori `assets/`.

## Struktur Proyek

```text
makmurq/
├── assets/
│   ├── fonts/                 # Font Poppins
│   └── images/                # Logo, ilustrasi, dan aset visual
├── lib/
│   ├── app/
│   │   ├── navigation/        # Navigasi utama aplikasi
│   │   └── router/            # Konfigurasi rute GoRouter
│   ├── core/
│   │   ├── constants/         # Konstanta aplikasi dan database
│   │   ├── database/          # Inisialisasi, migrasi, dan seed database
│   │   ├── errors/            # Penanganan exception
│   │   ├── security/          # Autentikasi, sesi, audit, backup, enkripsi
│   │   ├── theme/             # Warna dan tema aplikasi
│   │   ├── utils/             # Formatter dan validator
│   │   └── widgets/           # Widget umum
│   ├── data/
│   │   ├── models/            # Model data
│   │   └── repositories/      # Akses dan pengelolaan data
│   ├── features/              # Modul fitur aplikasi
│   │   ├── auth/              # Autentikasi dan registrasi
│   │   ├── dashboard/         # Dashboard
│   │   ├── eoq/               # Perhitungan, riwayat, dan hasil EOQ
│   │   ├── items/             # Data barang
│   │   ├── purchases/         # Pembelian dan pemindaian nota
│   │   ├── reports/           # Laporan
│   │   ├── sales/             # Penjualan
│   │   ├── settings/          # Pengaturan
│   │   ├── stock/             # Persediaan dan mutasi stok
│   │   ├── suppliers/         # Pemasok
│   │   └── users/             # Pengelolaan pengguna
│   ├── shared/
│   │   ├── enums/              # Enum yang digunakan bersama
│   │   └── widgets/            # Widget lintas fitur
│   └── main.dart              # Titik masuk aplikasi
├── test/
│   ├── unit/                  # Pengujian unit
│   └── widget/                # Pengujian widget
├── pubspec.yaml               # Konfigurasi dan dependensi Flutter
└── README.md
```

## Persyaratan

Pastikan perangkat pengembangan telah memiliki:
- Flutter SDK yang sesuai dengan batas versi pada `pubspec.yaml`.
- Dart SDK yang disertakan dengan Flutter.
- Android Studio dan Android SDK jika ingin menjalankan aplikasi di Android.
- Browser yang didukung Flutter jika ingin menjalankan target Web.

Periksa instalasi Flutter dengan perintah:

```bash
flutter doctor
```

## Instalasi dan Menjalankan Aplikasi

1. Clone repositori atau ekstrak arsip proyek.
2. Buka terminal pada direktori utama proyek (direktori yang berisi `pubspec.yaml`).
3. Unduh dependensi:

   ```bash
   flutter pub get
   ```

4. Periksa perangkat yang tersedia:

   ```bash
   flutter devices
   ```

5. Jalankan aplikasi pada perangkat yang dipilih:

   ```bash
   flutter run
   ```

Untuk menjalankan target Web, gunakan:

```bash
flutter run -d chrome
```

Untuk membuat build Web:

```bash
flutter build web
```

> **Catatan arsip proyek:** ZIP yang didokumentasikan di sini berisi `lib/`, `assets/`, `test/`, dan berkas konfigurasi Flutter, tetapi tidak menyertakan direktori platform seperti `android/` atau `web/`. Jika direktori platform belum tersedia pada salinan lokal, buat konfigurasi platform yang diperlukan dari direktori proyek menggunakan `flutter create .`, lalu jalankan kembali `flutter pub get`. Tinjau perubahan konfigurasi sebelum melakukan build.

## Alur Penggunaan Awal

1. Pada database yang belum memiliki akun, aplikasi mengarahkan pengguna ke halaman registrasi.
2. Setelah akun pengelola dibuat, penggunaan berikutnya dimulai dari halaman login.
3. Setelah berhasil login, pengguna masuk ke navigasi utama aplikasi.
4. Data barang dan pemasok awal dapat diisikan oleh mekanisme seed ketika tabel terkait masih kosong.
5. Data transaksi contoh bersifat opsional dan hanya dimasukkan ketika database masih dalam kondisi awal yang memenuhi pemeriksaan pada kode aplikasi.

## Database

- Database dikelola melalui `lib/core/database/app_database.dart`.
- Definisi perubahan skema berada di `lib/core/database/database_migrations.dart`.
- Data awal berada di `lib/core/database/seed_data.dart`.
- Migrasi database dijalankan secara bertahap berdasarkan versi database.
- Foreign key SQLite diaktifkan saat koneksi database dikonfigurasi.
- Pada Web, implementasi `sqflite_common_ffi_web` menggunakan IndexedDB sebagai media penyimpanan.

## Pengujian

Jalankan seluruh pengujian dengan:

```bash
flutter test
```

Untuk memeriksa masalah analisis statis Dart:

```bash
flutter analyze
```

Folder `test/unit/` saat ini memuat pengujian terkait kalkulator EOQ, bantuan EOQ, dan kode barang. Pengujian widget berada di `test/`.

## Catatan

- Aplikasi dirancang menggunakan penyimpanan lokal/offline; ketersediaan fitur tertentu tetap bergantung pada dukungan platform dan plugin yang digunakan.
- Fitur OCR Google ML Kit tidak tersedia secara seragam di semua target. Periksa implementasi platform dan dokumentasi plugin sebelum mengaktifkannya pada target tertentu.
- Jangan memasukkan file database berisi data operasional, kredensial, PIN, atau informasi sensitif ke repositori publik.
- Sesuaikan dokumentasi ini apabila fitur, dependensi, atau target platform proyek berubah.

---

Dikembangkan untuk mendukung pengelolaan persediaan **Toko Makmur**.
