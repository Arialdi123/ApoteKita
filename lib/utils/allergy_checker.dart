import '../models/cart_item.dart';
import '../models/medicine.dart';
import '../services/medicine_service.dart';

/// Hasil pencocokan alergi pada satu item keranjang.
class AllergyMatch {
  final String medicineId;
  final String medicineName;
  final List<String> matchedAllergens;

  const AllergyMatch({
    required this.medicineId,
    required this.medicineName,
    required this.matchedAllergens,
  });
}

/// Utility terpisah untuk mendeteksi potensi alergi obat berdasarkan daftar alergi user.
class AllergyChecker {
  AllergyChecker._();

  /// Memeriksa kecocokan satu [Medicine] terhadap daftar [userAllergies].
  /// Pencocokan dilakukan secara case-insensitive terhadap nama, nama generik,
  /// komposisi (`ingredients`), dan kata kunci (`keywords`) obat.
  static List<String> findMatchingAllergensForMedicine(
    Medicine medicine,
    List<String> userAllergies,
  ) {
    final cleanedAllergies = userAllergies
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList();
    if (cleanedAllergies.isEmpty) return const [];

    final searchableText = [
      medicine.name,
      medicine.genericName,
      medicine.ingredients,
      ...medicine.keywords,
    ].join(' ').toLowerCase();

    final matches = <String>[];
    final seenLower = <String>{};

    for (final allergen in cleanedAllergies) {
      final lower = allergen.toLowerCase();
      if (seenLower.contains(lower)) continue;
      if (searchableText.contains(lower)) {
        seenLower.add(lower);
        matches.add(allergen);
      }
    }
    return matches;
  }

  /// Memeriksa kecocokan satu [CartItem] terhadap daftar [userAllergies].
  /// Memanfaatkan data lengkap [Medicine] dari `MedicineService` jika tersedia.
  static List<String> findMatchingAllergensForCartItem(
    CartItem item,
    List<String> userAllergies, {
    Medicine? medicine,
  }) {
    final resolved =
        medicine ?? MedicineService().getMedicineByIdSync(item.medicineId);
    if (resolved != null) {
      return findMatchingAllergensForMedicine(resolved, userAllergies);
    }

    final fallbackMedicine = Medicine(
      id: item.medicineId,
      name: item.medicineName,
      genericName: item.genericName,
      category: '',
      price: item.price,
      stock: item.stock,
      imageIcon: item.imageIcon,
      description: '',
      indication: '',
      ingredients: '',
      dosage: '',
      sideEffects: '',
      warning: '',
    );
    return findMatchingAllergensForMedicine(fallbackMedicine, userAllergies);
  }

  /// Memeriksa seluruh item di keranjang dan mengembalikan daftar kecocokan alergi.
  static List<AllergyMatch> checkCart(
    List<CartItem> items,
    List<String> userAllergies, {
    Medicine? Function(String medicineId)? medicineLookup,
  }) {
    if (userAllergies.isEmpty || items.isEmpty) return const [];

    final results = <AllergyMatch>[];
    for (final item in items) {
      final med = medicineLookup != null
          ? medicineLookup(item.medicineId)
          : MedicineService().getMedicineByIdSync(item.medicineId);
      final matched = findMatchingAllergensForCartItem(
        item,
        userAllergies,
        medicine: med,
      );
      if (matched.isNotEmpty) {
        results.add(
          AllergyMatch(
            medicineId: item.medicineId,
            medicineName: item.medicineName,
            matchedAllergens: matched,
          ),
        );
      }
    }
    return results;
  }

  /// Menggabungkan seluruh nama alergen unik yang terdeteksi dari hasil [checkCart].
  static List<String> uniqueMatchedAllergens(List<AllergyMatch> matches) {
    final result = <String>[];
    final seen = <String>{};
    for (final match in matches) {
      for (final allergen in match.matchedAllergens) {
        final lower = allergen.toLowerCase();
        if (seen.add(lower)) {
          result.add(allergen);
        }
      }
    }
    return result;
  }
}
