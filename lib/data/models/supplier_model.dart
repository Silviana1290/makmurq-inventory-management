class SupplierModel {
  const SupplierModel({
    this.id,
    required this.name,
    this.phone,
    this.address,
    this.usualItemCodes = const [],
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
    this.notaCount = 0,
  });

  final int? id;
  final String name;
  final String? phone, address;
  final List<String> usualItemCodes;
  final bool isActive;
  final String createdAt, updatedAt;
  final int notaCount; // hasil join, tidak disimpan

  String get initial => name.isEmpty ? '?' : name[0].toUpperCase();

  factory SupplierModel.fromMap(Map<String, Object?> m) => SupplierModel(
    id: m['id'] as int?,
    name: m['name'] as String,
    phone: m['phone'] as String?,
    address: m['address'] as String?,
    usualItemCodes: ((m['usual_item_codes'] as String?) ?? '')
        .split(',')
        .where((e) => e.trim().isNotEmpty)
        .toList(),
    isActive: (m['is_active'] as int) == 1,
    createdAt: m['created_at'] as String,
    updatedAt: m['updated_at'] as String,
    notaCount: (m['nota_count'] as int?) ?? 0,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'phone': phone,
    'address': address,
    'usual_item_codes': usualItemCodes.join(','),
    'is_active': isActive ? 1 : 0,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  SupplierModel copyWith({int? id, bool? isActive}) => SupplierModel(
    id: id ?? this.id,
    name: name,
    phone: phone,
    address: address,
    usualItemCodes: usualItemCodes,
    isActive: isActive ?? this.isActive,
    createdAt: createdAt,
    updatedAt: updatedAt,
    notaCount: notaCount,
  );
}
