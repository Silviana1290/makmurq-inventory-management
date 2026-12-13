import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'eoq_equations.dart';

/// Bantuan "Cara Kerja Rumus" untuk pemilik toko.
///
/// Dipakai di halaman Parameter, Perhitungan, dan Hasil EOQ:
///  - [EoqHelpButton]  : ikon (?) di AppBar / kartu → membuka seluruh bantuan.
///  - [EoqHelpIcon]    : ikon (?) kecil di judul langkah → langsung membuka
///                       topik yang bersangkutan.
///  - [showEoqHelp]    : membuka lembar bantuan dari mana pun.
///
/// Contoh angka memakai satu kasus yang sama di semua topik supaya bisa
/// diikuti dari awal sampai akhir:
///   D = 1.200 dus/tahun, S = Rp 50.000, C = Rp 30.000, i = 20 %
///   → H = Rp 6.000 → Q* = 141,42 → Q = 141 dus
///   d̄ = 3,3 dus/hari, σ_d = 1,5, lead time = 4 hari, layanan 95 % (Z = 1,65)

class EoqHelpTopic {
  const EoqHelpTopic({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.formula,
    required this.meaning,
    required this.how,
    required this.example,
    this.tip,
  });

  final String id;
  final String title;

  /// Satu kalimat: "untuk apa angka ini".
  final String subtitle;

  /// Rumus dalam teks (boleh beberapa baris).
  final String formula;

  /// Daftar "simbol = arti" dalam bahasa sehari-hari.
  final List<String> meaning;

  /// Langkah kerja, urut.
  final List<String> how;

  /// Contoh angka nyata.
  final String example;

  /// Saran praktis (opsional).
  final String? tip;
}

const List<EoqHelpTopic> eoqHelpTopics = [
  EoqHelpTopic(
    id: 'alur',
    title: 'Gambaran besar: apa yang dihitung aplikasi?',
    subtitle: 'Menjawab dua pertanyaan: BERAPA banyak sekali pesan, dan KAPAN harus pesan lagi.',
    formula: 'D, S, C, i  →  H  →  Q*  →  TIC, N, T\n'
        'd̄, σ_d, lead time, Z  →  SS  →  ROP',
    meaning: [
      'EOQ (Q*) = jumlah sekali pesan yang membuat biaya pesan + biaya simpan paling kecil.',
      'ROP = batas stok. Begitu stok menyentuh angka itu, saatnya memesan lagi.',
      'SS = stok cadangan supaya toko tidak kosong saat penjualan melonjak atau kiriman telat.',
    ],
    how: [
      'Isi D (penjualan setahun), S (ongkos tiap pesan), C (harga beli), dan i (persen biaya simpan).',
      'Aplikasi menghitung H, lalu Q*, lalu turunannya: TIC, N, dan T.',
      'Dari catatan penjualan harian + lead time + tingkat layanan, aplikasi menghitung SS dan ROP.',
      'Hasil akhir: "pesan sebanyak Q setiap kali stok menyentuh ROP".',
    ],
    example: 'Kasus contoh di seluruh bantuan ini: D = 1.200 dus/tahun, S = Rp 50.000, '
        'C = Rp 30.000, i = 20 %. Anda bisa mengikuti angkanya dari topik ke topik.',
  ),
  EoqHelpTopic(
    id: 'd',
    title: 'D — Kebutuhan per tahun',
    subtitle: 'Berapa banyak barang yang laku dalam setahun.',
    formula: 'D = total barang keluar (penjualan) dalam 12 bulan',
    meaning: [
      'D = jumlah satuan (dus / unit / galon) yang terjual dalam setahun.',
    ],
    how: [
      'Aplikasi menjumlahkan semua penjualan barang tersebut selama 12 bulan terakhir.',
      'Angka ini muncul sebagai saran dan boleh Anda ubah bila tahun depan diperkirakan lebih ramai atau lebih sepi.',
      'D dipakai di hampir semua rumus: makin laku barangnya, makin besar Q*.',
    ],
    example: 'Kalau dalam 12 bulan terjual 1.200 dus, maka D = 1.200 dus/tahun.',
    tip: 'Yang dihitung adalah penjualan, bukan pembelian. Jadi pastikan penjualan harian rajin dicatat.',
  ),
  EoqHelpTopic(
    id: 's',
    title: 'S — Biaya sekali pesan',
    subtitle: 'Ongkos yang keluar setiap kali Anda membuat satu pesanan, berapa pun jumlah barangnya.',
    formula: 'S = ongkir + komunikasi + pengelolaan + administrasi + lain-lain',
    meaning: [
      'Ongkir = ongkos kirim/jemput barang (terisi otomatis dari rata-rata nota).',
      'Komunikasi = pulsa, internet, telepon ke pemasok.',
      'Pengelolaan = nilai waktu untuk menyusun dan mengecek pesanan.',
      'Administrasi = cetak nota, pembayaran, pencatatan.',
      'Lain-lain = bongkar muat dan biaya kecil lainnya.',
    ],
    how: [
      'Isi tiap komponen dalam rupiah untuk SATU kali pesan.',
      'Aplikasi menjumlahkan semuanya menjadi S total.',
      'Makin besar S, makin hemat bila memesan sekaligus banyak (jarang pesan tapi besar).',
    ],
    example: 'Ongkir Rp 30.000 + pulsa Rp 5.000 + waktu Rp 10.000 + administrasi Rp 5.000 = S Rp 50.000 per pesanan.',
    tip: 'Komponen yang belum ada buktinya boleh diisi perkiraan Anda; tandai sumber datanya "Perlu konfirmasi".',
  ),
  EoqHelpTopic(
    id: 'h',
    title: 'C, i, H — Biaya simpan',
    subtitle: 'Berapa rupiah yang "hilang" untuk menyimpan satu satuan barang selama setahun.',
    formula: 'H = C × i',
    meaning: [
      'C = harga beli per satuan (diambil dari data barang).',
      'i = persen biaya simpan per tahun: modal yang tertahan, tempat, tenaga angkat, dan risiko barang rusak atau turun mutu.',
      'H = biaya simpan satu satuan selama setahun, dalam rupiah.',
    ],
    how: [
      'Ambil harga beli C.',
      'Kalikan dengan persentase i (20 % ditulis 0,20).',
      'Hasilnya H. Makin mahal barang atau makin besar i, makin mahal menimbun stok.',
    ],
    example: 'C = Rp 30.000 dan i = 20 % → H = 30.000 × 0,20 = Rp 6.000 per dus per tahun. '
        'Artinya menyimpan 1 dus setahun "memakan" Rp 6.000.',
    tip: 'Barang yang mudah rusak atau musiman (misalnya kurma) layak diberi i lebih tinggi.',
  ),
  EoqHelpTopic(
    id: 'q',
    title: 'Q* — Jumlah sekali pesan paling hemat (EOQ)',
    subtitle: 'Berapa dus/unit sebaiknya dipesan dalam satu kali pesan.',
    formula: 'Q* = √( 2 × D × S ÷ H )',
    meaning: [
      'Q* = jumlah pesan yang paling hemat.',
      'D = kebutuhan setahun, S = biaya sekali pesan, H = biaya simpan per satuan per tahun.',
    ],
    how: [
      'Pesan sedikit-sedikit: biaya simpan kecil, tapi Anda sering pesan sehingga biaya pesan menumpuk.',
      'Pesan banyak sekaligus: biaya pesan kecil, tapi gudang penuh sehingga biaya simpan membengkak.',
      'Q* adalah titik temu kedua biaya itu, yaitu jumlah yang membuat totalnya paling rendah.',
      'Karena pembelian harus utuh (tidak bisa 141,42 dus), aplikasi membandingkan biaya (pesan + simpan) pada bilangan bulat di bawah dan di atas Q*, lalu memilih yang lebih murah.',
    ],
    example: 'Q* = √(2 × 1.200 × 50.000 ÷ 6.000) = √20.000 = 141,42. '
        'Dibandingkan: 141 dus → biaya ± Rp 848.532, 142 dus → ± Rp 848.535. '
        'Yang lebih murah dipilih, jadi Q = 141 dus per pesanan.',
  ),
  EoqHelpTopic(
    id: 'tic',
    title: 'TIC — Total biaya persediaan setahun',
    subtitle: 'Seluruh biaya terkait persediaan barang ini dalam setahun.',
    formula: 'TIC = (D ÷ Q) × S  +  (Q ÷ 2) × H  +  D × C',
    meaning: [
      '(D ÷ Q) × S = biaya pesan setahun (berapa kali pesan × biaya sekali pesan).',
      '(Q ÷ 2) × H = biaya simpan setahun. Dibagi 2 karena rata-rata stok di gudang kira-kira separuh dari jumlah pesan (stok turun dari penuh hingga habis).',
      'D × C = biaya membeli barangnya. Nilainya sama untuk cara lama maupun EOQ, jadi tidak memengaruhi penghematan.',
    ],
    how: [
      'Hitung biaya pesan setahun.',
      'Hitung biaya simpan setahun.',
      'Jumlahkan, lalu tambahkan biaya beli barang.',
      '"Hemat biaya relevan" membandingkan (biaya pesan + simpan) pada pola pesan Anda saat ini dengan pola EOQ.',
    ],
    example: 'Q = 141: biaya pesan = (1.200 ÷ 141) × 50.000 ≈ Rp 425.532; '
        'biaya simpan = (141 ÷ 2) × 6.000 = Rp 423.000; jumlahnya ≈ Rp 848.532. '
        'Ditambah D × C = Rp 36.000.000 → TIC ≈ Rp 36.848.532.',
  ),
  EoqHelpTopic(
    id: 'n',
    title: 'N — Berapa kali pesan setahun',
    subtitle: 'Seberapa sering Anda akan memesan bila memakai Q.',
    formula: 'N = D ÷ Q',
    meaning: [
      'N = jumlah pesanan per tahun (bisa pecahan, artinya rata-rata).',
    ],
    how: [
      'Bagi kebutuhan setahun dengan jumlah sekali pesan.',
      'Makin besar Q, makin jarang pesan (N kecil).',
    ],
    example: 'N = 1.200 ÷ 141 = 8,51 kali per tahun, kira-kira 8 sampai 9 kali pesan setahun.',
  ),
  EoqHelpTopic(
    id: 't',
    title: 'T — Jarak antar pesanan',
    subtitle: 'Setiap berapa hari kira-kira Anda memesan lagi.',
    formula: 'T = 365 ÷ N  (hari)',
    meaning: [
      'T = rata-rata jarak waktu antar dua pesanan, dalam hari.',
    ],
    how: [
      'Bagi 365 hari dengan jumlah pesanan setahun (N).',
      'Gunakan sebagai gambaran jadwal belanja rutin. Kapan persisnya harus pesan ditentukan oleh ROP.',
    ],
    example: 'T = 365 ÷ 8,51 = 42,9 hari, jadi sekitar tiap 6 minggu.',
  ),
  EoqHelpTopic(
    id: 'stat',
    title: 'd̄ dan σ_d — Rata-rata dan naik-turun penjualan harian',
    subtitle: 'Seberapa banyak barang laku per hari, dan seberapa tidak menentu angkanya.',
    formula: 'd̄ = rata-rata penjualan per hari\n'
        'σ_d = simpangan baku penjualan harian',
    meaning: [
      'd̄ = rata-rata barang laku per hari.',
      'σ_d = ukuran "naik-turunnya" penjualan dari hari ke hari. Makin besar, makin tidak menentu.',
      'MA-3 = rata-rata penjualan 3 bulan terakhir, untuk melihat tren.',
      'Bulan "ramai/janggal" = bulan yang penjualannya jauh di atas atau di bawah biasanya, misalnya Ramadan atau musim umrah dan haji.',
    ],
    how: [
      'Aplikasi mengambil catatan penjualan harian dari Mutasi Stok.',
      'd̄ dihitung dari rata-ratanya; σ_d dari seberapa jauh angka tiap hari menyimpang dari rata-rata itu.',
      'Makin lama histori penjualan (disarankan minimal 6 bulan), makin bisa dipercaya angkanya.',
    ],
    example: 'Rata-rata laku 3,3 dus/hari. Kadang 1 dus, kadang 6 dus, simpangan bakunya 1,5.',
    tip: 'Hari tanpa penjualan tetap perlu tercatat sebagai 0 agar rata-rata tidak terlalu tinggi.',
  ),
  EoqHelpTopic(
    id: 'lt',
    title: 'Lead time dan tingkat layanan (Z)',
    subtitle: 'Dua pilihan Anda yang menentukan seberapa aman stok.',
    formula: 'Lead time = tanggal barang tiba − tanggal pesan\n'
        'Tingkat layanan 90 % → Z 1,28 · 95 % → 1,65 · 97 % → 1,88 · 98 % → 2,05 · 99 % → 2,33',
    meaning: [
      'Lead time = berapa hari menunggu sejak memesan sampai barang tiba.',
      'Tingkat layanan = peluang stok tidak habis saat ada pembeli selama menunggu kiriman. 95 % artinya dari 100 kali siklus pesan, sekitar 95 kali aman.',
      'Z = angka pengali dari tabel statistik untuk tingkat layanan itu. Anda cukup memilih persennya, Z terisi otomatis.',
    ],
    how: [
      'Isi lead time dari pengalaman/catatan pemasok.',
      'Pilih tingkat layanan. Makin tinggi, makin jarang kehabisan, tapi stok cadangan makin banyak dan modal makin tertahan.',
    ],
    example: 'Pemasok biasanya mengirim 4 hari setelah dipesan → lead time = 4 hari. '
        'Anda memilih layanan 95 % → Z = 1,65.',
    tip: 'Barang laris atau musiman (Ramadan) cocok dengan layanan lebih tinggi; barang yang jarang laku cukup 90 %.',
  ),
  EoqHelpTopic(
    id: 'ss',
    title: 'SS — Stok pengaman',
    subtitle: 'Stok cadangan agar tidak kehabisan saat penjualan melonjak atau kiriman telat.',
    formula: 'SS = Z × σ_d × √LT',
    meaning: [
      'Z = angka dari tingkat layanan.',
      'σ_d = naik-turun penjualan harian.',
      'LT = lead time (hari). Akar (√) dipakai karena naik-turun penjualan tidak selalu searah, jadi tidak bertambah lurus mengikuti jumlah hari.',
    ],
    how: [
      'Kalikan Z dengan σ_d dan akar dari lead time.',
      'Hasilnya dibulatkan ke atas ke satuan utuh.',
      'Makin tidak menentu penjualan, makin lama menunggu kiriman, dan makin tinggi layanan yang diinginkan, makin besar SS.',
      'Rumus ini mengasumsikan lead time pemasok relatif tetap. Bila lead time sering berubah-ubah, hasil SS bisa lebih kecil dari kebutuhan sebenarnya.',
    ],
    example: 'SS = 1,65 × 1,5 × √4 = 1,65 × 1,5 × 2 = 4,95, dibulatkan menjadi 5 dus.',
  ),
  EoqHelpTopic(
    id: 'rop',
    title: 'ROP — Kapan harus pesan lagi',
    subtitle: 'Batas stok: begitu stok menyentuh angka ini, segera pesan.',
    formula: 'ROP = d̄ × LT + SS',
    meaning: [
      'd̄ × LT = barang yang kira-kira terjual selama Anda menunggu kiriman.',
      'SS = stok pengaman.',
    ],
    how: [
      'Hitung barang yang terpakai selama menunggu: rata-rata harian × lead time.',
      'Tambahkan stok pengaman.',
      'Hasil dibulatkan ke atas. Saat stok di rak/gudang turun sampai ROP, pesan sebanyak Q.',
      'Hitungan stok sebaiknya termasuk barang yang sudah dipesan tapi belum datang, supaya tidak memesan dua kali.',
    ],
    example: 'ROP = 3,3 × 4 + 5 = 18,2 → 19 dus. Stok tinggal 19 dus berarti pesan 141 dus. '
        'Kartu ROP di halaman hasil berwarna merah ("PESAN SEKARANG") bila stok sudah di batas itu atau di bawahnya.',
  ),
  EoqHelpTopic(
    id: 'status',
    title: 'Arti "Sumber data"',
    subtitle: 'Penanda seberapa bisa dipercaya sebuah angka.',
    formula: 'FAKTUAL  >  PERLU KONFIRMASI  >  SIMULASI',
    meaning: [
      'FAKTUAL = angka berasal dari data nyata di aplikasi, misalnya harga beli dari nota.',
      'PERLU KONFIRMASI = angka dari perkiraan atau wawancara yang belum dicek dengan bukti.',
      'SIMULASI = angka asumsi sementara, misalnya i = 20 %.',
    ],
    how: [
      'Setiap parameter diberi status.',
      'Status hasil akhir mengikuti parameter yang paling lemah. Satu angka berstatus simulasi membuat hasilnya berstatus simulasi.',
      'Ubah status lewat pilihan "Sumber data" setelah angkanya dicek.',
    ],
    example: 'D dan C faktual tetapi i masih asumsi → hasil EOQ ditandai SIMULASI sampai i dikonfirmasi.',
  ),
];

/// Membuka lembar bantuan. [topicId] membuka dan menggulir ke topik itu.
Future<void> showEoqHelp(BuildContext context, {String? topicId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.krem,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _EoqHelpSheet(initialTopic: topicId),
  );
}

/// Tombol (?) untuk AppBar.
class EoqHelpButton extends StatelessWidget {
  const EoqHelpButton({super.key, this.topicId});
  final String? topicId;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Bantuan: cara kerja rumus',
    icon: const Icon(Icons.help_outline),
    onPressed: () => showEoqHelp(context, topicId: topicId),
  );
}

/// Ikon (?) kecil di sebelah judul langkah.
class EoqHelpIcon extends StatelessWidget {
  const EoqHelpIcon({super.key, required this.topicId});
  final String topicId;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: () => showEoqHelp(context, topicId: topicId),
    radius: 18,
    child: const Padding(
      padding: EdgeInsets.all(4),
      child: Icon(Icons.help_outline, size: 18, color: AppColors.emerald),
    ),
  );
}

class _EoqHelpSheet extends StatefulWidget {
  const _EoqHelpSheet({this.initialTopic});
  final String? initialTopic;

  @override
  State<_EoqHelpSheet> createState() => _EoqHelpSheetState();
}

class _EoqHelpSheetState extends State<_EoqHelpSheet> {
  final Map<String, GlobalKey> _keys = {
    for (final t in eoqHelpTopics) t.id: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    final id = widget.initialTopic;
    if (id != null && id != eoqHelpTopics.first.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[id]?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 250),
            alignment: 0.02,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.97,
      builder: (context, scroll) {
        return Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.emas,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Bantuan: cara kerja rumus',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.emeraldTua,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Ketuk salah satu topik untuk melihat artinya, cara kerjanya, '
                  'dan contoh angkanya.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.tinta),
                ),
              ),
            ),
            Expanded(
              child: Theme(
                data: Theme.of(context).copyWith(
                  dividerColor: Colors.transparent,
                ),
                child: SingleChildScrollView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: Column(
                    children: [
                      for (final t in eoqHelpTopics)
                        _TopicTile(
                          key: _keys[t.id],
                          topic: t,
                          expanded: t.id == widget.initialTopic ||
                              (widget.initialTopic == null &&
                                  t.id == eoqHelpTopics.first.id),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({super.key, required this.topic, required this.expanded});
  final EoqHelpTopic topic;
  final bool expanded;

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: .8,
        color: AppColors.emerald,
      ),
    ),
  );

  Widget _bullet(String text, {String? marker}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 18,
          child: Text(
            marker ?? '•',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.emerald,
            ),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 11.5, height: 1.4),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = topic;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: expanded,
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: Text(
          t.title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.emeraldTua,
          ),
        ),
        subtitle: Text(
          t.subtitle,
          style: const TextStyle(fontSize: 10.5, color: AppColors.tinta),
        ),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(10),
            ),
            child:
                eoqEquationFor(t.id, color: AppColors.emeraldTua) ??
                Text(
                  t.formula,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.emeraldTua,
                    height: 1.5,
                  ),
                ),
          ),
          _label('ARTINYA'),
          for (final m in t.meaning) _bullet(m),
          _label('CARA KERJANYA'),
          for (var i = 0; i < t.how.length; i++)
            _bullet(t.how[i], marker: '${i + 1}.'),
          _label('CONTOH'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.emasMuda.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              t.example,
              style: const TextStyle(fontSize: 11.5, height: 1.4),
            ),
          ),
          if (t.tip != null) ...[
            _label('TIPS'),
            Text(t.tip!, style: const TextStyle(fontSize: 11.5, height: 1.4)),
          ],
        ],
      ),
    );
  }
}
