import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:share_plus/share_plus.dart';

import 'seasonal_plan_service.dart';

/// Ekspor "Rencana Bulanan Musiman" ke Excel (.xlsx).
///
/// Berkas ditulis langsung sebagai SpreadsheetML: setiap kolom turunan
/// berisi RUMUS Excel (agar perjalanan angka bisa ditelusuri, sama seperti
/// contoh Excel revisi semhas) sekaligus NILAI hasil aplikasi sebagai nilai
/// tersimpan. Karena rumus Excel meniru [SeasonalPlanService] persis,
/// angka yang tampil di Excel = angka pada kartu di aplikasi.
class SeasonalExcelExport {
  SeasonalExcelExport._();

  static const _mime =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static String fileName(String itemCode, DateTime now) =>
      'Prediksi_Musiman_${itemCode}_'
      '${now.year}${_two(now.month)}${_two(now.day)}.xlsx';

  static Future<void> share({
    required SeasonalPlan plan,
    required String itemCode,
    required String itemName,
    required String unit,
    required String period,
  }) async {
    final now = DateTime.now();
    final name = fileName(itemCode, now);
    final bytes = build(
      plan: plan,
      itemCode: itemCode,
      itemName: itemName,
      unit: unit,
      period: period,
      now: now,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: _mime, name: name)],
        fileNameOverrides: [name],
        subject: 'Prediksi musiman $itemCode',
        text: 'Rencana bulanan musiman $itemName — Toko Makmur',
      ),
    );
  }

  // Baris tabel: header di baris 10, bulan di 11..22, total di 23.
  static const _hdr = 10, _first = 11, _total = 23;

  /// Membangun isi berkas .xlsx (publik agar dapat diuji).
  static Uint8List build({
    required SeasonalPlan plan,
    required String itemCode,
    required String itemName,
    required String unit,
    required String period,
    required DateTime now,
  }) {
    final a = Archive();
    void add(String path, String xml) =>
        a.addFile(ArchiveFile.bytes(path, utf8.encode(xml)));
    add('[Content_Types].xml', _contentTypes);
    add('_rels/.rels', _rootRels);
    add('xl/workbook.xml', _workbook);
    add('xl/_rels/workbook.xml.rels', _workbookRels);
    add('xl/styles.xml', _styles);
    add(
      'xl/worksheets/sheet1.xml',
      sheetXml(
        plan: plan,
        itemCode: itemCode,
        itemName: itemName,
        unit: unit,
        period: period,
        now: now,
      ),
    );
    return ZipEncoder().encodeBytes(a);
  }

  /// XML lembar kerja (publik agar dapat diuji).
  static String sheetXml({
    required SeasonalPlan plan,
    required String itemCode,
    required String itemName,
    required String unit,
    required String period,
    required DateTime now,
  }) {
    final rows = <int, List<String>>{};
    void put(int r, String cell) => rows.putIfAbsent(r, () => []).add(cell);
    void tx(String ref, String v, [int s = 0]) =>
        put(_row(ref), _str(ref, v, s));
    void nu(String ref, num v, [int s = 0]) =>
        put(_row(ref), _num(ref, v, s));
    void fn(String ref, String f, num v, [int s = 0]) =>
        put(_row(ref), _fNum(ref, f, v, s));
    void fs(String ref, String f, String v, [int s = 0]) =>
        put(_row(ref), _fStr(ref, f, v, s));

    final q = plan.q;
    final d = plan.annualDemand;
    final thr = SeasonalPlanService.peakThreshold;

    // ---- Identitas & parameter
    tx('A1', 'Prediksi Bulanan Musiman — $itemCode $itemName', _sTitle);
    tx(
      'A2',
      'Diekspor dari MAKMURQ ${_two(now.day)}/${_two(now.month)}/${now.year}. '
      'Angka sama dengan kartu Rencana Bulanan Musiman di aplikasi.',
    );
    tx('A3', 'Periode EOQ');
    tx('C3', period);
    tx('A4', 'Satuan');
    tx('C4', unit);
    tx('A5', 'D tahunan ($unit)', _sBold);
    nu('C5', d, _sKey1);
    tx('D5', 'Jumlah penjualan 12 bulan terakhir');
    tx('A6', 'Q per pesan (hasil EOQ)', _sBold);
    nu('C6', q, _sKey0);
    tx('A7', 'Batas bulan ramai (indeks ≥)');
    nu('C7', thr, _sNum2);
    tx('A8', 'Bulan berdata');
    nu('C8', plan.monthsWithData);
    if (plan.preliminary) {
      tx(
        'D8',
        'Histori < 12 bulan: bulan tanpa data dianggap normal (indeks 1).',
      );
    }

    // ---- Header tabel
    const headers = [
      'Bulan', 'Histori penjualan', 'Indeks musiman', 'Status',
      'Rata-rata D/12', 'Prediksi', 'Lonjakan di atas rata-rata',
      'Kurang dari rata-rata', 'Kebutuhan kumulatif',
      'Stok jika barang datang merata', 'Pesan bulan ini (kali)',
      'Barang datang', 'Stok akhir rencana musiman',
    ];
    for (var c = 0; c < headers.length; c++) {
      tx('${_col(c)}$_hdr', headers[c], _sHeader);
    }

    // ---- Baris bulan (rumus Excel meniru SeasonalPlanService)
    var cum = 0.0;
    for (var i = 0; i < plan.months.length; i++) {
      final m = plan.months[i];
      final r = _first + i;
      final p = m.isPeak;
      cum += m.forecast;
      tx('A$r', m.label, p ? _sTextP : _sText);
      if (m.history == null) {
        tx('B$r', '-', p ? _sTextP : _sText);
      } else {
        nu('B$r', m.history!, p ? _sNum1P : _sNum1);
      }
      nu('C$r', m.index, p ? _sNum2P : _sNum2B);
      fs('D$r', 'IF(C$r>=\$C\$7,"Ramai","Normal")',
          p ? 'Ramai' : 'Normal', p ? _sTextP : _sText);
      fn('E$r', '\$C\$5/12', m.average, p ? _sNum1P : _sNum1);
      fn('F$r', 'E$r*C$r', m.forecast, p ? _sNum1P : _sNum1);
      fn('G$r', 'MAX(0,F$r-E$r)', m.surplus, p ? _sNum1P : _sNum1);
      fn('H$r', 'MAX(0,E$r-F$r)', m.deficit, p ? _sNum1P : _sNum1);
      fn('I$r', 'SUM(\$F\$$_first:F$r)', cum, p ? _sNum1P : _sNum1);
      fn('J$r', '\$E\$$_first*${i + 1}-I$r', m.flatEndStock,
          m.flatEndStock < -0.5 ? _sRed : (p ? _sNum1P : _sNum1));
      final prev = i == 0 ? '0' : 'ROUNDUP(ROUND(I${r - 1},6)/\$C\$6,0)';
      fn('K$r', 'ROUNDUP(ROUND(I$r,6)/\$C\$6,0)-$prev', m.orders,
          p ? _sIntP : _sInt);
      fn('L$r', 'K$r*\$C\$6', m.supply, p ? _sIntP : _sInt);
      fn('M$r', 'ROUNDUP(ROUND(I$r,6)/\$C\$6,0)*\$C\$6-I$r',
          m.endStock, p ? _sNum1P : _sNum1);
    }

    // ---- Total
    const t = _total, l = _first + 11;
    tx('A$t', 'Total 1 tahun', _sBold);
    fn('F$t', 'SUM(F$_first:F$l)', plan.totalForecast, _sKey1);
    fn('G$t', 'SUM(G$_first:G$l)', plan.totalSurplus, _sKey1);
    fn('H$t', 'SUM(H$_first:H$l)', plan.totalDeficit, _sKey1);
    fn('K$t', 'SUM(K$_first:K$l)', plan.totalOrders, _sKey0);
    fn('L$t', 'SUM(L$_first:L$l)', plan.totalOrders * q, _sKey0);

    // ---- Kesimpulan
    String f1(double v) => v.toStringAsFixed(1);
    final peakCount = plan.peaks.length;
    final flatShort = plan.flatShortMonths.length;
    tx('A25', 'Kesimpulan', _sTitle);
    final concl = <(String, String, String)>[
      (
        'Σ prediksi 12 bulan = D?',
        'IF(ABS(F$t-C5)<0.5,"Ya — bulan ramai sudah termasuk dalam D","Tidak")',
        plan.annualCovered
            ? 'Ya — bulan ramai sudah termasuk dalam D'
            : 'Tidak',
      ),
      (
        'Jumlah bulan ramai',
        'COUNTIF(D$_first:D$l,"Ramai")&" bulan"',
        '$peakCount bulan',
      ),
      (
        'Σ lonjakan = Σ kekurangan?',
        'IF(ABS(G$t-H$t)<0.01,"Ya ("&FIXED(G$t,1)&" = "&FIXED(H$t,1)&")","Tidak")',
        plan.surplusBalanced
            ? 'Ya (${f1(plan.totalSurplus)} = ${f1(plan.totalDeficit)})'
            : 'Tidak',
      ),
      (
        'Tercover per tahun?',
        'IF(ABS(F$t-C5)<0.5,"YA — D tahunan mencakup lonjakan","TIDAK")',
        plan.annualCovered ? 'YA — D tahunan mencakup lonjakan' : 'TIDAK',
      ),
      (
        'Bulan kurang jika pesan merata',
        'COUNTIF(J$_first:J$l,"<-0.5")&" bulan"',
        '$flatShort bulan',
      ),
      (
        'Tercover tiap bulan dengan rencana musiman?',
        'IF(MIN(M$_first:M$l)>=-0.000001,"YA — stok akhir tidak pernah minus","TIDAK")',
        plan.allMonthsCovered
            ? 'YA — stok akhir tidak pernah minus'
            : 'TIDAK',
      ),
      (
        'Total pesan setahun',
        'K$t&" kali (D/Q = "&FIXED(C5/C6,2)&")"',
        '${plan.totalOrders} kali (D/Q = ${(d / q).toStringAsFixed(2)})',
      ),
    ];
    for (var k = 0; k < concl.length; k++) {
      final r = 26 + k;
      nu('A$r', k + 1, _sBold);
      tx('B$r', concl[k].$1, _sBold);
      fs('E$r', concl[k].$2, concl[k].$3, _sKeyText);
    }
    tx(
      'A34',
      'Rumus: Prediksi = (D/12) × indeks musiman; indeks = rata-rata penjualan '
      'bulan itu ÷ rata-rata seluruh bulan (dinormalkan agar rata-ratanya 1). '
      'Pesanan mengikuti kebutuhan kumulatif: ⌈Σprediksi ÷ Q⌉.',
    );
    tx(
      'A35',
      'Catatan: kalender Hijriah maju ±11 hari per tahun, sehingga bulan ramai '
      'bergeser; indeks perlu dihitung ulang setiap tahun.',
    );

    // ---- Susun XML
    final sb = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<worksheet xmlns="http://schemas.openxmlformats.org/'
          'spreadsheetml/2006/main">')
      ..write('<sheetViews><sheetView workbookViewId="0">'
          '<pane xSplit="1" ySplit="$_hdr" topLeftCell="B${_hdr + 1}" '
          'activePane="bottomRight" state="frozen"/></sheetView></sheetViews>')
      ..write('<cols>');
    const widths = [9, 12, 11, 9, 11, 11, 12, 12, 12, 13, 11, 11, 13];
    for (var c = 0; c < widths.length; c++) {
      sb.write('<col min="${c + 1}" max="${c + 1}" width="${widths[c]}" '
          'customWidth="1"/>');
    }
    sb.write('</cols><sheetData>');
    final keys = rows.keys.toList()..sort();
    for (final r in keys) {
      final ht = r == _hdr ? ' ht="45" customHeight="1"' : '';
      sb.write('<row r="$r"$ht>');
      final cells = rows[r]!
        ..sort((x, y) => _colIndex(x).compareTo(_colIndex(y)));
      cells.forEach(sb.write);
      sb.write('</row>');
    }
    sb.write('</sheetData></worksheet>');
    return sb.toString();
  }

  // ---------------- helper sel
  static int _row(String ref) =>
      int.parse(ref.replaceAll(RegExp(r'[A-Z]'), ''));
  static int _colIndex(String cellXml) {
    final m = RegExp(r'r="([A-Z]+)').firstMatch(cellXml)!.group(1)!;
    return m.codeUnits.fold(0, (a, c) => a * 26 + (c - 64));
  }

  static String _col(int i) => String.fromCharCode(65 + i);
  static String _two(int v) => v.toString().padLeft(2, '0');
  static String _esc(String v) => v
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
  static String _n(num v) => v is int
      ? '$v'
      : (v.isFinite ? v.toString() : '0');
  static String _str(String r, String v, int s) =>
      '<c r="$r" s="$s" t="inlineStr"><is><t xml:space="preserve">'
      '${_esc(v)}</t></is></c>';
  static String _num(String r, num v, int s) =>
      '<c r="$r" s="$s"><v>${_n(v)}</v></c>';
  static String _fNum(String r, String f, num v, int s) =>
      '<c r="$r" s="$s"><f>${_esc(f)}</f><v>${_n(v)}</v></c>';
  static String _fStr(String r, String f, String v, int s) =>
      '<c r="$r" s="$s" t="str"><f>${_esc(f)}</f><v>${_esc(v)}</v></c>';

  // ---------------- gaya (indeks cellXfs pada _styles)
  static const _sTitle = 1, _sHeader = 2, _sText = 3, _sNum1 = 4,
      _sNum2B = 5, _sInt = 6, _sTextP = 7, _sNum1P = 8, _sNum2P = 9,
      _sIntP = 10, _sBold = 11, _sKey1 = 12, _sRed = 13, _sKeyText = 14,
      _sKey0 = 15, _sNum2 = 16;

  static const _styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<numFmts count="2"><numFmt numFmtId="164" formatCode="0.0"/>'
      '<numFmt numFmtId="165" formatCode="0.00"/></numFmts>'
      '<fonts count="5">'
      '<font><sz val="10"/><name val="Arial"/></font>'
      '<font><b/><sz val="10"/><name val="Arial"/></font>'
      '<font><b/><sz val="10"/><color rgb="FFFFFFFF"/><name val="Arial"/></font>'
      '<font><b/><sz val="13"/><color rgb="FF0B4F3C"/><name val="Arial"/></font>'
      '<font><b/><sz val="10"/><color rgb="FFC00000"/><name val="Arial"/></font>'
      '</fonts>'
      '<fills count="5">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FF0B4F3C"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFF6E3A1"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFDDEFE7"/></patternFill></fill>'
      '</fills>'
      '<borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border>'
      '<border><left style="thin"><color rgb="FFBBBBBB"/></left>'
      '<right style="thin"><color rgb="FFBBBBBB"/></right>'
      '<top style="thin"><color rgb="FFBBBBBB"/></top>'
      '<bottom style="thin"><color rgb="FFBBBBBB"/></bottom><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="17">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' // 0
      '<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1"/>' // 1 judul
      '<xf numFmtId="0" fontId="2" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
      '<alignment horizontal="center" vertical="center" wrapText="1"/></xf>' // 2 header
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1"/>' // 3
      '<xf numFmtId="164" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1"/>' // 4
      '<xf numFmtId="165" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1"/>' // 5
      '<xf numFmtId="1" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1"/>' // 6
      '<xf numFmtId="0" fontId="0" fillId="3" borderId="1" xfId="0" applyFill="1" applyBorder="1"/>' // 7
      '<xf numFmtId="164" fontId="0" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFill="1" applyBorder="1"/>' // 8
      '<xf numFmtId="165" fontId="0" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFill="1" applyBorder="1"/>' // 9
      '<xf numFmtId="1" fontId="0" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFill="1" applyBorder="1"/>' // 10
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>' // 11
      '<xf numFmtId="164" fontId="1" fillId="4" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1"/>' // 12
      '<xf numFmtId="164" fontId="4" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyBorder="1"/>' // 13
      '<xf numFmtId="0" fontId="1" fillId="4" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>' // 14
      '<xf numFmtId="1" fontId="1" fillId="4" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1"/>' // 15
      '<xf numFmtId="165" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' // 16
      '</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>';

  static const _contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';

  static const _rootRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  static const _workbook =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="Prediksi Musiman" sheetId="1" r:id="rId1"/></sheets>'
      '<calcPr calcId="191029" fullCalcOnLoad="1"/>'
      '</workbook>';

  static const _workbookRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';
}
