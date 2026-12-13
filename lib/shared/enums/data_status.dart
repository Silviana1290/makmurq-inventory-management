/// Status data sesuai aturan Subbab 3.11 — wajib tersimpan di database.
enum DataStatus { faktual, perluKonfirmasi, simulasi }

extension DataStatusX on DataStatus {
  String get db => switch (this) {
    DataStatus.faktual => 'faktual',
    DataStatus.perluKonfirmasi => 'perlu_konfirmasi',
    DataStatus.simulasi => 'simulasi',
  };

  String get label => switch (this) {
    DataStatus.faktual => 'FAKTUAL',
    DataStatus.perluKonfirmasi => 'PERLU KONFIRMASI',
    DataStatus.simulasi => 'SIMULASI',
  };

  static DataStatus fromDb(String v) => DataStatus.values.firstWhere(
    (e) => e.db == v,
    orElse: () => DataStatus.perluKonfirmasi,
  );

  /// Status keseluruhan = status terendah dari daftar parameter.
  static DataStatus worst(Iterable<DataStatus> list) {
    if (list.contains(DataStatus.simulasi)) return DataStatus.simulasi;
    if (list.contains(DataStatus.perluKonfirmasi)) {
      return DataStatus.perluKonfirmasi;
    }
    return DataStatus.faktual;
  }
}
