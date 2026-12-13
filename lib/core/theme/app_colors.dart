import 'package:flutter/material.dart';

/// Palet resmi mengikuti Tabel 2.1 dokumen desain antarmuka.
class AppColors {
  AppColors._();

  // Warna utama
  static const emeraldTua = Color(0xFF04352B);
  static const emerald = Color(0xFF0A6B55);
  static const hijauSegar = Color(0xFF14946F);
  static const mint = Color(0xFFE3F5EC);

  // Aksen emas
  static const emas = Color(0xFFE3A82B);
  static const emasMuda = Color(0xFFF2C14E);

  // Penanda fungsional
  static const cokelatKurma = Color(0xFFA2602C);
  static const terakota = Color(0xFFD2512F);
  static const biruAir = Color(0xFF1B8FA6);

  static const cokelatTua = Color(0xFF5D4037);

  /// Kategori Coklat memakai COKELAT TUA (#5D4037) — warna ke-13 yang kini
  /// sah dirinci pada Tabel 2.1 dokumen Desain Antarmuka Berwarna
  /// (sebelumnya hanya tertulis 'cokelat tua' tanpa kode, sedangkan tabel
  /// palet berhenti di dua belas warna).

  // Latar & teks
  static const krem = Color(0xFFFFFAEE);
  static const pasir = Color(0xFFF6ECD3);
  static const tinta = Color(0xFF14231F);

  /// Warna penanda kategori barang (cek Tabel 2.1: Kurma = cokelat kurma,
  /// Air = biru air; warna chip Coklat tidak ada di 12 warna — konfirmasi
  /// ke dosen pembimbing atau pakai versi gelap dari cokelat kurma).
  static const kategoriBarang = {
    'kurma': cokelatKurma,
    'coklat': cokelatTua,
    'air': biruAir,
  };

  static Color kategori(String kategori) =>
      kategoriBarang[kategori] ?? emeraldTua;
}
