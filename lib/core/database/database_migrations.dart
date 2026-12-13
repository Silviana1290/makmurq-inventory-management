class DatabaseMigrations {
  DatabaseMigrations._();

  /// Uang = INTEGER rupiah. Tanggal = TEXT ISO 8601.
  static const List<String> v1 = [
    '''
    CREATE TABLE users (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      full_name   TEXT NOT NULL,
      username    TEXT NOT NULL UNIQUE,
      pin_hash    TEXT NOT NULL,
      pin_salt    TEXT NOT NULL,
      role        TEXT NOT NULL DEFAULT 'pemilik',
      created_at  TEXT NOT NULL,
      updated_at  TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE items (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      code            TEXT    NOT NULL UNIQUE,
      name            TEXT    NOT NULL,
      category        TEXT    NOT NULL CHECK (category IN ('kurma','coklat','air')),
      unit            TEXT    NOT NULL,
      purchase_price  INTEGER NOT NULL CHECK (purchase_price >= 0),
      stock           INTEGER NOT NULL DEFAULT 0 CHECK (stock >= 0),
      min_stock       INTEGER NOT NULL DEFAULT 0 CHECK (min_stock >= 0),
      is_active       INTEGER NOT NULL DEFAULT 1,
      created_at      TEXT    NOT NULL,
      updated_at      TEXT    NOT NULL
    )
    ''',
    '''
    CREATE TABLE suppliers (
      id                INTEGER PRIMARY KEY AUTOINCREMENT,
      name              TEXT NOT NULL,
      phone             TEXT,
      address           TEXT,
      usual_item_codes  TEXT,
      is_active         INTEGER NOT NULL DEFAULT 1,
      created_at        TEXT NOT NULL,
      updated_at        TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE purchases (
      id             INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_no     TEXT    NOT NULL UNIQUE,
      supplier_id    INTEGER NOT NULL REFERENCES suppliers(id),
      purchase_date  TEXT    NOT NULL,
      subtotal       INTEGER NOT NULL DEFAULT 0,
      shipping_cost  INTEGER NOT NULL DEFAULT 0,
      total          INTEGER NOT NULL DEFAULT 0,
      payment_method TEXT    NOT NULL CHECK (payment_method IN ('tunai','kredit')),
      note           TEXT,
      created_at     TEXT    NOT NULL
    )
    ''',
    '''
    CREATE TABLE purchase_details (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      purchase_id INTEGER NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
      item_id     INTEGER NOT NULL REFERENCES items(id),
      item_name   TEXT    NOT NULL,
      unit        TEXT    NOT NULL,
      qty         INTEGER NOT NULL CHECK (qty > 0),
      unit_price  INTEGER NOT NULL CHECK (unit_price >= 0),
      line_total  INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE stock_movements (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      item_id         INTEGER NOT NULL REFERENCES items(id),
      type            TEXT    NOT NULL CHECK (type IN ('masuk','keluar','penyesuaian')),
      qty             INTEGER NOT NULL CHECK (qty != 0),
      balance_before  INTEGER NOT NULL,
      balance_after   INTEGER NOT NULL,
      ref_type        TEXT    NOT NULL CHECK (ref_type IN ('pembelian','manual','koreksi')),
      ref_id          INTEGER,
      note            TEXT,
      occurred_at     TEXT    NOT NULL,
      created_by      INTEGER REFERENCES users(id)
    )
    ''',
    '''
    CREATE TABLE eoq_parameters (
      id                   INTEGER PRIMARY KEY AUTOINCREMENT,
      item_id              INTEGER NOT NULL REFERENCES items(id),
      period               TEXT    NOT NULL,
      demand               INTEGER NOT NULL CHECK (demand > 0),
      order_cost           INTEGER NOT NULL CHECK (order_cost >= 0),
      item_cost            INTEGER NOT NULL CHECK (item_cost >= 0),
      holding_rate         REAL    NOT NULL CHECK (holding_rate >= 0),
      holding_cost         INTEGER NOT NULL CHECK (holding_cost >= 0),
      demand_status        TEXT    NOT NULL DEFAULT 'faktual'
                           CHECK (demand_status IN ('faktual','perlu_konfirmasi','simulasi')),
      order_cost_status    TEXT    NOT NULL DEFAULT 'faktual'
                           CHECK (order_cost_status IN ('faktual','perlu_konfirmasi','simulasi')),
      item_cost_status     TEXT    NOT NULL DEFAULT 'faktual'
                           CHECK (item_cost_status IN ('faktual','perlu_konfirmasi','simulasi')),
      holding_rate_status  TEXT    NOT NULL DEFAULT 'faktual'
                           CHECK (holding_rate_status IN ('faktual','perlu_konfirmasi','simulasi')),
      note                 TEXT,
      created_by           INTEGER REFERENCES users(id),
      created_at           TEXT    NOT NULL
    )
    ''',
    '''
    CREATE TABLE eoq_results (
      id               INTEGER PRIMARY KEY AUTOINCREMENT,
      parameter_id     INTEGER NOT NULL REFERENCES eoq_parameters(id),
      item_id          INTEGER NOT NULL REFERENCES items(id),
      version          INTEGER NOT NULL,
      q_star           REAL    NOT NULL,
      q_final          INTEGER NOT NULL,
      order_frequency  REAL    NOT NULL,
      interval_days    REAL    NOT NULL,
      tic              INTEGER NOT NULL,
      status           TEXT    NOT NULL DEFAULT 'faktual'
                       CHECK (status IN ('faktual','perlu_konfirmasi','simulasi')),
      is_active        INTEGER NOT NULL DEFAULT 0,
      saved_at         TEXT    NOT NULL,
      UNIQUE (item_id, version)
    )
    ''',
    'CREATE INDEX idx_mov_item_date ON stock_movements(item_id, occurred_at)',
    'CREATE INDEX idx_purch_date ON purchases(purchase_date)',
    'CREATE INDEX idx_pdetail_purchase ON purchase_details(purchase_id)',
    'CREATE INDEX idx_eoqres_item ON eoq_results(item_id, is_active)',
  ];

  /// Migrasi v1 → v2: revisi penguji 2026.
  ///
  /// - eoq_parameters: rincian komponen biaya pemesanan S
  ///   (ongkir, komunikasi, pengelolaan, administrasi, lain-lain)
  ///   sesuai revisi penguji no. 1.
  /// - eoq_results: lead time, tingkat layanan, safety stock, dan
  ///   reorder point sesuai revisi penguji no. 3 (Persamaan 2.5-2.6).
  ///
  /// Gunakan `ALTER TABLE ... ADD COLUMN` agar data lama aman;
  /// jangan DROP tabel berisi riwayat.
  static const List<String> v2 = [
    'ALTER TABLE eoq_parameters ADD COLUMN cost_shipping INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_parameters ADD COLUMN cost_communication INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_parameters ADD COLUMN cost_handling INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_parameters ADD COLUMN cost_admin INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_parameters ADD COLUMN cost_other INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_parameters ADD COLUMN cost_note TEXT',
    'ALTER TABLE eoq_results ADD COLUMN lead_time_days INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_results ADD COLUMN service_level INTEGER NOT NULL DEFAULT 95',
    'ALTER TABLE eoq_results ADD COLUMN daily_mean REAL NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_results ADD COLUMN demand_std_dev REAL NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_results ADD COLUMN safety_stock INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE eoq_results ADD COLUMN reorder_point INTEGER NOT NULL DEFAULT 0',
  ];

  /// Migrasi v2 → v3: penyelarasan penuh dengan revisi Bab III (Tabel 3.4),
  /// klausul nullable SS/ROP, penyimpanan D desimal penuh, dan audit log.
  ///
  /// eoq_parameters:
  /// - demand bertipe REAL: D disimpan sebagai desimal penuh; pembulatan ke
  ///   unit kemasan terdekat hanya terjadi pada tampilan/rekomendasi
  ///   (lihat subbab 4.4.1 proposal);
  /// - lima parameter pendukung SS/ROP menjadi kolom nullable:
  ///   lead_time_days, avg_daily_demand, demand_stddev, service_level, z_value.
  ///   Kolom tetap NULL sampai data dikonfirmasi pengelola (batasan 1.4 butir 5).
  /// eoq_results:
  /// - safety_stock dan reorder_point menjadi nullable; terisi hanya bila
  ///   seluruh input SS/ROP valid;
  /// - kolom input (lead_time_days, service_level, daily_mean, demand_std_dev)
  ///   dipindah ke eoq_parameters sesuai Tabel 3.4 — nilai yang berlaku dari
  ///   versi terbaru ikut disalin ke parameter lalu dibuang dari hasil.
  /// audit_log: jejak keterlacakan seperti dijanjikan subbab 3.10 — waktu,
  /// pelaku, operasi, objek, hasil; TIDAK pernah menyimpan PIN, kata sandi,
  /// atau kunci.
  static const List<String> v3 = [
    'PRAGMA foreign_keys = OFF',
    // 1. eoq_parameters: demand REAL + lima input SS/ROP nullable (Tabel 3.4).
    //    Input era v2 yang tersimpan pada eoq_results ikut disalin.
    '''
    CREATE TABLE eoq_parameters_new (
      id                   INTEGER PRIMARY KEY AUTOINCREMENT,
      item_id              INTEGER NOT NULL REFERENCES items(id),
      period               TEXT    NOT NULL,
      demand               REAL    NOT NULL CHECK (demand > 0),
      order_cost           INTEGER NOT NULL CHECK (order_cost >= 0),
      item_cost            INTEGER NOT NULL CHECK (item_cost >= 0),
      holding_rate         REAL    NOT NULL CHECK (holding_rate >= 0),
      holding_cost         INTEGER NOT NULL CHECK (holding_cost >= 0),
      demand_status        TEXT    NOT NULL DEFAULT 'perlu_konfirmasi'
                           CHECK (demand_status IN ('faktual','perlu_konfirmasi','simulasi')),
      order_cost_status    TEXT    NOT NULL DEFAULT 'perlu_konfirmasi'
                           CHECK (order_cost_status IN ('faktual','perlu_konfirmasi','simulasi')),
      item_cost_status     TEXT    NOT NULL DEFAULT 'faktual'
                           CHECK (item_cost_status IN ('faktual','perlu_konfirmasi','simulasi')),
      holding_rate_status  TEXT    NOT NULL DEFAULT 'simulasi'
                           CHECK (holding_rate_status IN ('faktual','perlu_konfirmasi','simulasi')),
      lead_time_days       INTEGER,
      avg_daily_demand     REAL,
      demand_stddev        REAL,
      service_level        INTEGER,
      z_value              REAL,
      cost_shipping        INTEGER NOT NULL DEFAULT 0,
      cost_communication   INTEGER NOT NULL DEFAULT 0,
      cost_handling        INTEGER NOT NULL DEFAULT 0,
      cost_admin           INTEGER NOT NULL DEFAULT 0,
      cost_other           INTEGER NOT NULL DEFAULT 0,
      cost_note            TEXT,
      note                 TEXT,
      created_by           INTEGER REFERENCES users(id),
      created_at           TEXT    NOT NULL
    )
    ''',
    '''
    INSERT INTO eoq_parameters_new (
      id, item_id, period, demand, order_cost, item_cost, holding_rate, holding_cost,
      demand_status, order_cost_status, item_cost_status, holding_rate_status,
      lead_time_days, avg_daily_demand, demand_stddev, service_level,
      cost_shipping, cost_communication, cost_handling, cost_admin, cost_other, cost_note,
      note, created_by, created_at)
    SELECT
      p.id, p.item_id, p.period, CAST(p.demand AS REAL), p.order_cost, p.item_cost,
      p.holding_rate, p.holding_cost,
      p.demand_status, p.order_cost_status, p.item_cost_status, p.holding_rate_status,
      CASE WHEN r.lead_time_days > 0 THEN r.lead_time_days END,
      CASE WHEN r.lead_time_days > 0 THEN r.daily_mean END,
      CASE WHEN r.lead_time_days > 0 THEN r.demand_std_dev END,
      CASE WHEN r.lead_time_days > 0 THEN r.service_level END,
      p.cost_shipping, p.cost_communication, p.cost_handling, p.cost_admin, p.cost_other, p.cost_note,
      p.note, p.created_by, p.created_at
    FROM eoq_parameters p
    LEFT JOIN eoq_results r ON r.parameter_id = p.id
     AND r.version = (SELECT MAX(r2.version) FROM eoq_results r2 WHERE r2.parameter_id = p.id)
    ''',
    'DROP TABLE eoq_parameters',
    'ALTER TABLE eoq_parameters_new RENAME TO eoq_parameters',
    // 2. eoq_results: safety_stock & reorder_point nullable; kolom input dibuang.
    '''
    CREATE TABLE eoq_results_new (
      id               INTEGER PRIMARY KEY AUTOINCREMENT,
      parameter_id     INTEGER NOT NULL REFERENCES eoq_parameters(id),
      item_id          INTEGER NOT NULL REFERENCES items(id),
      version          INTEGER NOT NULL,
      q_star           REAL    NOT NULL,
      q_final          INTEGER NOT NULL,
      order_frequency  REAL    NOT NULL,
      interval_days    REAL    NOT NULL,
      tic              INTEGER NOT NULL,
      safety_stock     INTEGER,
      reorder_point    INTEGER,
      status           TEXT    NOT NULL DEFAULT 'faktual'
                       CHECK (status IN ('faktual','perlu_konfirmasi','simulasi')),
      is_active        INTEGER NOT NULL DEFAULT 0,
      saved_at         TEXT    NOT NULL,
      UNIQUE (item_id, version)
    )
    ''',
    '''
    INSERT INTO eoq_results_new (
      id, parameter_id, item_id, version, q_star, q_final, order_frequency,
      interval_days, tic, safety_stock, reorder_point, status, is_active, saved_at)
    SELECT
      id, parameter_id, item_id, version, CAST(q_star AS REAL), q_final,
      CAST(order_frequency AS REAL), CAST(interval_days AS REAL), tic,
      CASE WHEN lead_time_days > 0 THEN safety_stock END,
      CASE WHEN lead_time_days > 0 THEN reorder_point END,
      status, is_active, saved_at
    FROM eoq_results
    ''',
    'DROP TABLE eoq_results',
    'ALTER TABLE eoq_results_new RENAME TO eoq_results',
    'CREATE INDEX idx_eoqres_item ON eoq_results(item_id, is_active)',
    // 3. Audit log (subbab 3.10) — tanpa PIN/kunci/sandi.
    '''
    CREATE TABLE audit_log (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      acted_at    TEXT    NOT NULL,
      user_id     INTEGER REFERENCES users(id),
      username    TEXT,
      action      TEXT    NOT NULL,
      object_ref  TEXT,
      result      TEXT    NOT NULL CHECK (result IN ('sukses','gagal')),
      detail      TEXT
    )
    ''',
    'CREATE INDEX idx_audit_time ON audit_log(acted_at)',
    'PRAGMA foreign_keys = ON',
  ];

  /// Migrasi v3 → v4: modul PENJUALAN.
  ///
  /// Mutasi "keluar" kini punya sumber transaksi sendiri (penjualan), sama
  /// seperti mutasi "masuk" bersumber dari nota pembelian.
  /// - items.sale_price: harga jual per satuan (0 = belum diatur).
  /// - sales / sale_details: transaksi penjualan; harga pokok (cost_price)
  ///   disalin saat transaksi agar laba tidak berubah bila harga beli berubah.
  /// - stock_movements: CHECK ref_type diperluas dengan 'penjualan'. SQLite
  ///   tidak dapat mengubah CHECK, jadi tabel dibangun ulang dengan data utuh.
  static const List<String> v4 = [
    'PRAGMA foreign_keys = OFF',
    'ALTER TABLE items ADD COLUMN sale_price INTEGER NOT NULL DEFAULT 0',
    '''
    CREATE TABLE sales (
      id             INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_no     TEXT    NOT NULL UNIQUE,
      sale_date      TEXT    NOT NULL,
      customer_name  TEXT,
      subtotal       INTEGER NOT NULL DEFAULT 0,
      discount       INTEGER NOT NULL DEFAULT 0 CHECK (discount >= 0),
      total          INTEGER NOT NULL DEFAULT 0,
      payment_method TEXT    NOT NULL CHECK (payment_method IN ('tunai','kredit')),
      status         TEXT    NOT NULL DEFAULT 'selesai' CHECK (status IN ('selesai','batal')),
      note           TEXT,
      created_by     INTEGER REFERENCES users(id),
      created_at     TEXT    NOT NULL,
      cancelled_at   TEXT
    )
    ''',
    '''
    CREATE TABLE sale_details (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      sale_id     INTEGER NOT NULL REFERENCES sales(id) ON DELETE CASCADE,
      item_id     INTEGER NOT NULL REFERENCES items(id),
      item_name   TEXT    NOT NULL,
      unit        TEXT    NOT NULL,
      qty         INTEGER NOT NULL CHECK (qty > 0),
      unit_price  INTEGER NOT NULL CHECK (unit_price >= 0),
      cost_price  INTEGER NOT NULL DEFAULT 0,
      line_total  INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE stock_movements_new (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      item_id         INTEGER NOT NULL REFERENCES items(id),
      type            TEXT    NOT NULL CHECK (type IN ('masuk','keluar','penyesuaian')),
      qty             INTEGER NOT NULL CHECK (qty != 0),
      balance_before  INTEGER NOT NULL,
      balance_after   INTEGER NOT NULL,
      ref_type        TEXT    NOT NULL CHECK (ref_type IN ('pembelian','penjualan','manual','koreksi')),
      ref_id          INTEGER,
      note            TEXT,
      occurred_at     TEXT    NOT NULL,
      created_by      INTEGER REFERENCES users(id)
    )
    ''',
    '''
    INSERT INTO stock_movements_new (
      id, item_id, type, qty, balance_before, balance_after,
      ref_type, ref_id, note, occurred_at, created_by)
    SELECT id, item_id, type, qty, balance_before, balance_after,
           ref_type, ref_id, note, occurred_at, created_by
    FROM stock_movements
    ''',
    'DROP TABLE stock_movements',
    'ALTER TABLE stock_movements_new RENAME TO stock_movements',
    'CREATE INDEX idx_mov_item_date ON stock_movements(item_id, occurred_at)',
    'CREATE INDEX idx_sale_date ON sales(sale_date)',
    'CREATE INDEX idx_sdetail_sale ON sale_details(sale_id)',
    'PRAGMA foreign_keys = ON',
  ];

  /// Migrasi v4 → v5: PERAN PEMILIK & PEGAWAI (use case laporan Bab 3.9).
  ///
  /// users.role lama bernilai 'pengelola' (satu akun admin) menjadi
  /// 'pemilik'; akun pegawai baru dibuat oleh pemilik lewat menu
  /// Kelola Akun Pegawai. users.is_active dipakai untuk menonaktifkan
  /// pegawai tanpa menghapus riwayat (sales.created_by, audit_log).
  static const List<String> v5 = [
    "UPDATE users SET role = 'pemilik' WHERE role = 'pengelola'",
    'ALTER TABLE users ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1',
  ];

  /// Migrasi v5 → v6: catatan opsional pada master barang.
  /// Kolom nullable supaya barang lama tetap valid tanpa perlu diisi ulang.
  static const List<String> v6 = [
    'ALTER TABLE items ADD COLUMN note TEXT',
  ];

  /// Migrasi v6 → v7 (revisi seminar hasil no. 1):
  /// persentase tambahan pada biaya pesan akhir.
  /// S akhir = (ongkir + komunikasi + pengelolaan + administrasi + lain-lain)
  ///           × (1 + p/100). Default 0 agar versi EOQ lama tidak berubah.
  static const List<String> v7 = [
    'ALTER TABLE eoq_parameters ADD COLUMN cost_percent REAL NOT NULL DEFAULT 0',
  ];
}
