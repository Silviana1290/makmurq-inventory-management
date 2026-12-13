enum MovementType { masuk, keluar, penyesuaian }

extension MovementTypeX on MovementType {
  String get db => name; // 'masuk' | 'keluar' | 'penyesuaian'
  String get label => switch (this) {
    MovementType.masuk => 'MASUK',
    MovementType.keluar => 'KELUAR',
    MovementType.penyesuaian => 'PENYESUAIAN',
  };
  static MovementType fromDb(String v) => MovementType.values.firstWhere(
    (e) => e.db == v,
    orElse: () => MovementType.penyesuaian,
  );
}
