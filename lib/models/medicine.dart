/// Model obat ApoteKita.
/// Semua field disesuaikan agar mudah dimap dari REST API response.
class Medicine {
  final String id;
  final String name;
  final String category;
  final int price; // dalam Rupiah
  final int stock;
  final String imageIcon; // nama icon Material (gunakan IconData key)
  final String imageUrl; // asset lokal ('assets/...') atau URL gambar produk
  final String description;
  final String indication;
  final String ingredients;
  final String dosage;
  final String sideEffects;
  final String warning;
  final List<String> keywords; // untuk search
  final String genericName;
  final String unit;
  final bool requiresPrescription;

  const Medicine({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.stock,
    required this.imageIcon,
    this.imageUrl = '',
    required this.description,
    required this.indication,
    required this.ingredients,
    required this.dosage,
    required this.sideEffects,
    required this.warning,
    this.keywords = const [],
    this.genericName = '',
    this.unit = 'Strip / Botol',
    this.requiresPrescription = false,
  });

  static const Map<String, String> defaultAssetsById = {
    'med-001': 'assets/medicines/med-001.jpg',
    'med-002': 'assets/medicines/med-002.jpg',
    'med-003': 'assets/medicines/med-003.jpg',
    'med-004': 'assets/medicines/med-004.jpg',
    'med-005': 'assets/medicines/med-005.jpg',
    'med-006': 'assets/medicines/med-006.jpg',
    'med-007': 'assets/medicines/med-007.jpg',
    'med-008': 'assets/medicines/med-008.jpg',
    'med-009': 'assets/medicines/med-009.jpg',
    'med-010': 'assets/medicines/med-010.jpg',
    'med-011': 'assets/medicines/med-011.jpg',
    'med-012': 'assets/medicines/med-012.jpg',
    'med-013': 'assets/medicines/med-013.jpg',
    'med-014': 'assets/medicines/med-014.jpg',
    'med-015': 'assets/medicines/med-015.jpg',
    'med-016': 'assets/medicines/med-016.jpg',
    'med-017': 'assets/medicines/med-017.jpg',
    'med-018': 'assets/medicines/med-018.jpg',
    'med-019': 'assets/medicines/med-019.jpg',
    'med-020': 'assets/medicines/med-020.jpg',
  };

  /// Mengembalikan path asset atau URL gambar produk (fallback otomatis untuk
  /// dokumen Firestore lama yang belum menyimpan field `imageUrl`).
  String get resolvedImageUrl =>
      imageUrl.trim().isNotEmpty ? imageUrl.trim() : (defaultAssetsById[id] ?? '');

  String get displayGenericName =>
      genericName.isNotEmpty ? genericName : ingredients;

  bool get isAvailable => stock > 0;

  String get formattedPrice {
    // Format harga ke "Rp X.XXX"
    final s = price.toString();
    final buffer = StringBuffer('Rp ');
    final len = s.length;
    for (int i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) buffer.write('.');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  /// Factory dari Map — untuk nanti koneksi REST API
  factory Medicine.fromMap(Map<String, dynamic> map) {
    return Medicine(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      category: map['category'] ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      stock: (map['stock'] as num?)?.toInt() ?? 0,
      imageIcon: map['imageIcon'] ?? 'medication',
      imageUrl: (map['imageUrl']?.toString().trim().isNotEmpty == true)
          ? map['imageUrl'].toString().trim()
          : (defaultAssetsById[map['id'] ?? ''] ?? ''),
      description: map['description'] ?? '',
      indication: map['indication'] ?? '',
      ingredients: map['ingredients'] ?? '',
      dosage: map['dosage'] ?? '',
      sideEffects: map['sideEffects'] ?? '',
      warning: map['warning'] ?? '',
      keywords: List<String>.from(map['keywords'] ?? []),
      genericName: map['genericName'] ?? '',
      unit: map['unit'] ?? 'Strip / Botol',
      requiresPrescription: map['requiresPrescription'] == true ||
          (map['warning']?.toString().toLowerCase().contains('resep dokter') ?? false),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'price': price,
      'stock': stock,
      'imageIcon': imageIcon,
      'imageUrl': imageUrl,
      'description': description,
      'indication': indication,
      'ingredients': ingredients,
      'dosage': dosage,
      'sideEffects': sideEffects,
      'warning': warning,
      'keywords': keywords,
      'genericName': genericName,
      'unit': unit,
      'requiresPrescription': requiresPrescription,
    };
  }
}

// ─── Kategori obat yang tersedia ──────────────────────────────────────────────
class MedicineCategory {
  static const String all = 'Semua';
  static const String obatBebas = 'Obat Bebas';
  static const String obatBebasTerbatas = 'Obat Bebas Terbatas';
  static const String vitamin = 'Vitamin';
  static const String suplemen = 'Suplemen';
  static const String obatBatuk = 'Obat Batuk';
  static const String obatFlu = 'Obat Flu';
  static const String obatDemam = 'Obat Demam';
  static const String obatPencernaan = 'Obat Pencernaan';
  static const String perawatanKulit = 'Perawatan Kulit';

  static const List<String> allCategories = [
    all,
    obatBebas,
    obatBebasTerbatas,
    vitamin,
    suplemen,
    obatBatuk,
    obatFlu,
    obatDemam,
    obatPencernaan,
    perawatanKulit,
  ];
}
