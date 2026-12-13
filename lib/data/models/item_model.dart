class ItemModel {
  const ItemModel({
    this.id,
    required this.code,
    required this.name,
    required this.category, // 'kurma' | 'coklat' | 'air'
    required this.unit,
    required this.purchasePrice,
    this.salePrice = 0,
    required this.stock,
    required this.minStock,
    this.isActive = true,
    this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String code, name, category, unit;
  final int purchasePrice, salePrice, stock, minStock;
  final bool isActive;
  final String? note;
  final String createdAt, updatedAt;

  bool get isLowStock => stock <= minStock;

  factory ItemModel.fromMap(Map<String, Object?> m) => ItemModel(
    id: m['id'] as int?,
    code: m['code'] as String,
    name: m['name'] as String,
    category: m['category'] as String,
    unit: m['unit'] as String,
    purchasePrice: m['purchase_price'] as int,
    salePrice: (m['sale_price'] as int?) ?? 0,
    stock: m['stock'] as int,
    minStock: m['min_stock'] as int,
    isActive: (m['is_active'] as int) == 1,
    note: m['note'] as String?,
    createdAt: m['created_at'] as String,
    updatedAt: m['updated_at'] as String,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'code': code,
    'name': name,
    'category': category,
    'unit': unit,
    'purchase_price': purchasePrice,
    'sale_price': salePrice,
    'stock': stock,
    'min_stock': minStock,
    'is_active': isActive ? 1 : 0,
    'note': note,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  ItemModel copyWith({
    int? id,
    int? stock,
    bool? isActive,
    String? note,
    bool clearNote = false,
    int? purchasePrice,
    int? salePrice,
    int? minStock,
    required String updatedAt,
    required String unit,
    required String code,
    required String name,
    required String category,
  }) => ItemModel(
    id: id ?? this.id,
    code: code,
    name: name,
    category: category,
    unit: unit,
    purchasePrice: purchasePrice ?? this.purchasePrice,
    salePrice: salePrice ?? this.salePrice,
    stock: stock ?? this.stock,
    minStock: minStock ?? this.minStock,
    isActive: isActive ?? this.isActive,
    note: clearNote ? null : (note ?? this.note),
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
