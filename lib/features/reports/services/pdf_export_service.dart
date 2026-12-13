import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../reports/controllers/report_controller.dart';

/// Ekspor PDF laporan — halaman 16 Desain Antarmuka Berwarna:
/// tombol Tampilkan DAN Ekspor; berkas dibagikan via share sheet.
class PdfExportService {
  static String fileName(ReportRequest req) {
    final safeLabel = req.label.replaceAll(RegExp(r'[^0-9A-Za-z_-]'), '_');

    return 'laporan_${req.type.name}_$safeLabel.pdf';
  }

  static Future<XFile> buildFile(
    List<Map<String, Object?>> rows,
    ReportRequest req,
  ) async {
    final doc = pw.Document();

    final keys = rows.isNotEmpty ? rows.first.keys.toList() : const <String>[];

    final stamp = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        build: (_) => [
          pw.Container(
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFF0A6B55),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'TOKO MAKMUR — ${_title(req.type)}',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
                pw.Text(
                  'MAKMURQ • ekspor lokal • periode ${req.label}',
                  style: pw.TextStyle(
                    fontSize: 10,
                    color: PdfColor.fromInt(0xFFE3F5EC),
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 10),

          if (keys.isEmpty)
            pw.Text(
              'Tidak ada data pada periode ini.',
              style: pw.TextStyle(fontSize: 11),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: keys.map(_label).toList(),
              data: rows
                  .map((r) => keys.map((k) => _cell(r[k], k)).toList())
                  .toList(),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: pw.TextStyle(fontSize: 8.5),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFE3F5EC),
              ),
              cellDecoration: (row, column, data) => pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(
                    color: PdfColor.fromInt(0xFFDCE7E1),
                    width: 0.4,
                  ),
                ),
              ),
            ),

          pw.SizedBox(height: 8),

          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Sumber: basis data lokal MAKMURQ '
                '(belum diverifikasi eksternal).',
                style: pw.TextStyle(fontSize: 8),
              ),
              pw.Text('Dibuat: $stamp', style: pw.TextStyle(fontSize: 8)),
            ],
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    return XFile.fromData(
      bytes,
      mimeType: 'application/pdf',
      name: fileName(req),
    );
  }

  static Future<void> share(
    List<Map<String, Object?>> rows,
    ReportRequest req,
  ) async {
    final file = await buildFile(rows, req);

    await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [fileName(req)],
        subject: 'Laporan MAKMURQ ${req.label}',
        text:
            'Laporan ${_title(req.type)} '
            '${req.label} — Toko Makmur',
      ),
    );
  }

  static String _title(ReportType t) => switch (t) {
    ReportType.stok => 'STOK BARANG',
    ReportType.pembelian => 'PEMBELIAN',
    ReportType.penjualan => 'PENJUALAN',
    ReportType.mutasi => 'MUTASI STOK',
    ReportType.eoq => 'HASIL EOQ',
  };

  static const _keyLabels = {
    'invoice_no': 'Nota',
    'purchase_date': 'Tanggal',
    'sale_date': 'Tanggal',
    'customer': 'Pelanggan',
    'profit': 'Laba',
    'occurred_at': 'Waktu',
    'code': 'Kode',
    'name': 'Nama',
    'supplier': 'Pemasok',
    'type': 'Gerak',
    'qty': 'Jumlah',
    'unit': 'Satuan',
    'unit_price': 'Harga',
    'line_total': 'Nilai',
    'subtotal': 'Subtotal',
    'shipping_cost': 'Ongkir',
    'total': 'Total',
    'payment_method': 'Bayar',
    'stock': 'Stok',
    'min_stock': 'Stok Min',
    'stock_value': 'Nilai Stok',
    'status': 'Status',
    'q_star': 'Q*',
    'q_final': 'Q',
    'order_frequency': 'N/tahun',
    'interval_days': 'T(hari)',
    'tic': 'TIC',
    'safety_stock': 'SS',
    'reorder_point': 'ROP',
    'note': 'Catatan',
    'balance_after': 'Saldo',
    'item': 'Barang',
  };

  static String _label(String k) {
    return _keyLabels[k] ?? k.replaceAll('_', ' ');
  }

  static String _cell(Object? v, String key) {
    if (v == null) return '-';

    if (v is String) return v;

    if (v is num) {
      const moneyKeys = {
        'unit_price',
        'line_total',
        'subtotal',
        'shipping_cost',
        'total',
        'stock_value',
        'tic',
        'profit',
      };

      if (moneyKeys.contains(key)) {
        return 'Rp${NumberFormat('#,##0', 'id').format(v.toInt())}';
      }

      return '$v';
    }

    return '$v';
  }
}
