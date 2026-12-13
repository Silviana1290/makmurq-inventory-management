class Validators {
  Validators._();

  static String? required(String? v, {String field = 'Kolom'}) =>
      (v == null || v.trim().isEmpty) ? '$field wajib diisi' : null;

  static String? pin(String? v) {
    if (v == null || v.isEmpty) return 'PIN wajib diisi';
    if (v.length != 6) return 'PIN harus 6 angka';
    if (!RegExp(r'^\d{6}$').hasMatch(v)) return 'PIN hanya boleh angka';
    return null;
  }

  static String? nonNegativeInt(String? v, {String field = 'Nilai'}) {
    final n = int.tryParse((v ?? '').replaceAll('.', '').trim());
    if (n == null || n < 0) return '$field harus angka ≥ 0';
    return null;
  }

  static String? positiveInt(String? v, {String field = 'Nilai'}) {
    final n = int.tryParse((v ?? '').replaceAll('.', '').trim());
    if (n == null || n <= 0) return '$field harus angka > 0';
    return null;
  }

  static String? username(String? v) {
    final e = required(v, field: 'Username');
    if (e != null) return e;
    if (v!.contains(' ')) return 'Username tanpa spasi';
    return null;
  }
}
