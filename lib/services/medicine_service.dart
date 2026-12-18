import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import '../models/medicine.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../data/medicine_data.dart';
import 'notification_service.dart';

/// Exception ketika stok salah satu obat tidak mencukupi saat checkout.
class InsufficientStockException implements Exception {
  final String medicineId;
  final String medicineName;
  final int requestedQty;
  final int availableStock;

  const InsufficientStockException({
    required this.medicineId,
    required this.medicineName,
    required this.requestedQty,
    required this.availableStock,
  });

  String get message {
    if (availableStock <= 0) {
      return 'Stok $medicineName sudah habis (sisa 0, diminta $requestedQty).';
    }
    return 'Stok $medicineName tidak mencukupi (sisa $availableStock, diminta $requestedQty).';
  }

  @override
  String toString() => message;
}

/// Pilihan pengurutan katalog obat.
enum MedicineSortOption {
  defaultOrder,
  nameAsc,
  nameDesc,
  priceAsc,
  priceDesc,
  stockAsc,
}

extension MedicineSortOptionExtension on MedicineSortOption {
  String get label {
    switch (this) {
      case MedicineSortOption.defaultOrder:
        return 'Urutan Default';
      case MedicineSortOption.nameAsc:
        return 'Nama A – Z';
      case MedicineSortOption.nameDesc:
        return 'Nama Z – A';
      case MedicineSortOption.priceAsc:
        return 'Harga Termurah';
      case MedicineSortOption.priceDesc:
        return 'Harga Termahal';
      case MedicineSortOption.stockAsc:
        return 'Stok Paling Sedikit';
    }
  }
}

/// Pilihan filter status stok obat.
enum StockFilterOption {
  all,
  available,
  lowStock,
  outOfStock,
}

extension StockFilterOptionExtension on StockFilterOption {
  String get label {
    switch (this) {
      case StockFilterOption.all:
        return 'Semua Stok';
      case StockFilterOption.available:
        return 'Tersedia (>20)';
      case StockFilterOption.lowStock:
        return 'Menipis (1–20)';
      case StockFilterOption.outOfStock:
        return 'Habis (0)';
    }
  }
}

/// Service untuk mengakses & mengelola data obat dari Cloud Firestore.
/// Mendukung CRUD real-time (Admin, Apoteker, Pegawai) dan otomatis sinkron ke Katalog Pengguna.
class MedicineService extends ChangeNotifier {
  // ─── Singleton ───────────────────────────────────────────────────────────────
  static final MedicineService _instance = MedicineService._internal();
  factory MedicineService() => _instance;

  final List<Medicine> _medicines = List<Medicine>.from(dummyMedicines);
  final Map<String, Medicine> _localMedicineOverrides = {};
  final Map<String, int> _overrideVersions = {};
  final Set<String> _deletedMedicineIds = {};
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _medicinesSub;

  MedicineService._internal() {
    initFirestoreSync();
  }

  void _recordLocalMedicineOverride(Medicine med) {
    _deletedMedicineIds.remove(med.id);
    _localMedicineOverrides[med.id] = med;
    _overrideVersions[med.id] = (_overrideVersions[med.id] ?? 0) + 1;
  }

  List<Medicine> _mergeWithLocalOverrides(List<Medicine> source) {
    if (_localMedicineOverrides.isEmpty && _deletedMedicineIds.isEmpty) {
      return source;
    }
    final result = <Medicine>[];
    final seenIds = <String>{};
    for (final med in source) {
      if (_deletedMedicineIds.contains(med.id)) continue;
      result.add(_localMedicineOverrides[med.id] ?? med);
      seenIds.add(med.id);
    }
    for (final med in _localMedicineOverrides.values) {
      if (_deletedMedicineIds.contains(med.id)) continue;
      if (seenIds.contains(med.id)) continue;
      result.insert(0, med);
    }
    return result;
  }

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _medicinesRef {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('medicines');
    } catch (_) {
      return null;
    }
  }

  /// Daftar obat di memori yang selalu sinkron untuk UI reaktif
  List<Medicine> get medicinesList => List.unmodifiable(_medicines);

  static const int lowStockThreshold = 20;

  /// Obat dengan stok menipis (<= 20, masih ada atau habis)
  List<Medicine> get lowStockMedicines =>
      _medicines.where((m) => m.stock <= lowStockThreshold).toList();

  /// Obat dengan stok kritis (1..20)
  List<Medicine> get criticalStockMedicines =>
      _medicines.where((m) => m.stock > 0 && m.stock <= lowStockThreshold).toList();

  /// Obat dengan stok habis (0)
  List<Medicine> get outOfStockMedicines =>
      _medicines.where((m) => m.stock <= 0).toList();

  void _notifyIfLowStock(Medicine updated, {int? previousStock}) {
    if (updated.stock <= lowStockThreshold &&
        (previousStock == null || updated.stock != previousStock)) {
      unawaited(NotificationService().notifyLowStockForAdminsAndStaff(updated));
    }
  }

  Future<void> initFirestoreSync() async {
    final ref = _medicinesRef;
    if (ref == null) return;

    try {
      final snapshot = await ref.get();
      if (snapshot.docs.isNotEmpty) {
        final loaded = _mergeWithLocalOverrides(
          snapshot.docs.map((doc) {
            final data = doc.data();
            data['id'] = doc.id;
            return Medicine.fromMap(data);
          }).toList(),
        );
        _medicines
          ..clear()
          ..addAll(loaded);
        notifyListeners();
      }

      // Aktifkan listener real-time agar perubahan stok selalu terpantau di semua role
      _medicinesSub ??= ref.snapshots().listen(
        (snap) {
          if (snap.docs.isNotEmpty) {
            final loaded = _mergeWithLocalOverrides(
              snap.docs.map((doc) {
                final data = doc.data();
                data['id'] = doc.id;
                return Medicine.fromMap(data);
              }).toList(),
            );
            _medicines
              ..clear()
              ..addAll(loaded);
            notifyListeners();
          }
        },
        onError: (e) {
          debugPrint('MedicineService realtime listener notice: $e');
        },
      );
    } catch (e) {
      debugPrint('MedicineService initFirestoreSync notice: $e');
    }
  }

  @override
  void dispose() {
    final sub = _medicinesSub;
    _medicinesSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }

  // ─── Get All Medicines ────────────────────────────────────────────────────────
  Future<List<Medicine>> getMedicines() async {
    final ref = _medicinesRef;
    if (ref != null) {
      try {
        final snapshot = await ref.get();
        if (snapshot.docs.isNotEmpty) {
          final loaded = _mergeWithLocalOverrides(
            snapshot.docs.map((doc) {
              final data = doc.data();
              data['id'] = doc.id;
              return Medicine.fromMap(data);
            }).toList(),
          );
          _medicines
            ..clear()
            ..addAll(loaded);
          return List.unmodifiable(_medicines);
        }
      } catch (e) {
        debugPrint('Firestore getMedicines error (using in-memory): $e');
      }
    }
    return List.unmodifiable(_medicines);
  }

  // ─── Get Medicine Stream (Realtime) ──────────────────────────────────────────
  Stream<List<Medicine>> getMedicinesStream() {
    final ref = _medicinesRef;
    if (ref == null) {
      return Stream.value(List<Medicine>.from(_medicines));
    }

    return ref.snapshots().map<List<Medicine>>((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        final loaded = _mergeWithLocalOverrides(
          snapshot.docs.map((doc) {
            final data = doc.data();
            data['id'] = doc.id;
            return Medicine.fromMap(data);
          }).toList(),
        );
        _medicines
          ..clear()
          ..addAll(loaded);
        return List<Medicine>.from(_medicines);
      }
      return List<Medicine>.from(_medicines);
    }).handleError((error) {
      debugPrint('Firestore getMedicinesStream error: $error');
      return List<Medicine>.from(_medicines);
    });
  }

  // ─── Get Medicine by ID ───────────────────────────────────────────────────────
  Future<Medicine?> getMedicineById(String id) async {
    try {
      final local = _medicines.firstWhere((m) => m.id == id);
      return local;
    } catch (_) {}

    final ref = _medicinesRef;
    if (ref != null) {
      try {
        final doc = await ref.doc(id).get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          data['id'] = doc.id;
          return Medicine.fromMap(data);
        }
      } catch (e) {
        debugPrint('Firestore getMedicineById error: $e');
      }
    }
    return null;
  }

  Medicine? getMedicineByIdSync(String id) {
    try {
      return _medicines.firstWhere((m) => m.id == id);
    } catch (_) {
      return null;
    }
  }

  // ─── CRUD & Manajemen Stok (Admin / Apoteker / Pegawai / Checkout) ──────────
  Future<Medicine> addMedicine(Medicine medicine) async {
    final newId = medicine.id.isNotEmpty
        ? medicine.id
        : 'med-${DateTime.now().millisecondsSinceEpoch}';
    final toSave = Medicine.fromMap({
      ...medicine.toMap(),
      'id': newId,
    });

    _medicines.insert(0, toSave);
    _recordLocalMedicineOverride(toSave);
    final version = _overrideVersions[newId];
    notifyListeners();

    final ref = _medicinesRef;
    if (ref != null) {
      try {
        await ref.doc(newId).set(toSave.toMap());
        if (_overrideVersions[newId] == version) {
          _localMedicineOverrides.remove(newId);
        }
      } catch (e) {
        debugPrint('Firestore addMedicine error: $e');
      }
    }
    return toSave;
  }

  Future<void> updateMedicine(Medicine updated) async {
    final idx = _medicines.indexWhere((m) => m.id == updated.id);
    final prevStock = idx != -1 ? _medicines[idx].stock : null;
    if (idx != -1) {
      _medicines[idx] = updated;
    } else {
      _medicines.insert(0, updated);
    }
    _recordLocalMedicineOverride(updated);
    final version = _overrideVersions[updated.id];
    notifyListeners();
    _notifyIfLowStock(updated, previousStock: prevStock);

    final ref = _medicinesRef;
    if (ref != null) {
      try {
        await ref
            .doc(updated.id)
            .set(updated.toMap(), SetOptions(merge: true));
        if (_overrideVersions[updated.id] == version) {
          _localMedicineOverrides.remove(updated.id);
        }
      } catch (e) {
        debugPrint('Firestore updateMedicine error: $e');
      }
    }
  }

  Future<void> updateStock(String medicineId, int newStock) async {
    final safeStock = newStock < 0 ? 0 : newStock;
    final idx = _medicines.indexWhere((m) => m.id == medicineId);
    if (idx == -1) return;

    final current = _medicines[idx];
    final prevStock = current.stock;
    final updated = Medicine.fromMap({
      ...current.toMap(),
      'stock': safeStock,
    });
    _medicines[idx] = updated;
    _recordLocalMedicineOverride(updated);
    final version = _overrideVersions[medicineId];
    notifyListeners();
    _notifyIfLowStock(updated, previousStock: prevStock);

    final ref = _medicinesRef;
    if (ref != null) {
      try {
        await ref.doc(medicineId).set({'stock': safeStock}, SetOptions(merge: true));
        if (_overrideVersions[medicineId] == version) {
          _localMedicineOverrides.remove(medicineId);
        }
      } catch (e) {
        debugPrint('Firestore updateStock fallback ke override sesi: $e');
      }
    }
  }

  /// Agregasi jumlah item per medicineId untuk menghindari duplikasi kunci dokumen.
  Map<String, _AggregatedItem> _aggregateCartItems(List<CartItem> items) {
    final grouped = <String, _AggregatedItem>{};
    for (final item in items) {
      if (item.quantity <= 0) continue;
      final existing = grouped[item.medicineId];
      if (existing != null) {
        grouped[item.medicineId] = _AggregatedItem(
          medicineId: item.medicineId,
          medicineName: existing.medicineName,
          quantity: existing.quantity + item.quantity,
        );
      } else {
        grouped[item.medicineId] = _AggregatedItem(
          medicineId: item.medicineId,
          medicineName: item.medicineName,
          quantity: item.quantity,
        );
      }
    }
    return grouped;
  }

  /// Kurangi stok semua obat dalam pesanan secara atomik menggunakan Firestore Transaction.
  /// Jika [orderToCreate] diberikan, dokumen order dibuat dalam transaksi yang sama.
  /// Melempar [InsufficientStockException] dan membatalkan seluruh transaksi jika ada stok kurang.
  Future<void> reduceStockForOrder(
    List<CartItem> items, {
    Order? orderToCreate,
  }) async {
    final grouped = _aggregateCartItems(items);
    if (grouped.isEmpty) return;

    final ref = _medicinesRef;
    bool hasFirebaseSession = false;
    if (ref != null) {
      try {
        final fbUser = fb_auth.FirebaseAuth.instance.currentUser;
        hasFirebaseSession = fbUser != null &&
            (orderToCreate == null || fbUser.uid == orderToCreate.userId);
      } catch (_) {
        hasFirebaseSession = false;
      }
    }

    if (ref != null && hasFirebaseSession) {
      final updatedStocks = <String, int>{};
      final overrideSnapshot = Map<String, Medicine>.from(_localMedicineOverrides);
      final versionSnapshot = Map<String, int>.from(_overrideVersions);

      try {
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          // 1. Fase READ: baca semua dokumen obat terlebih dahulu sebelum menulis apa pun
          final snapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
          for (final entry in grouped.entries) {
            snapshots[entry.key] = await transaction.get(ref.doc(entry.key));
          }

          // 2. Fase VALIDASI: pastikan stok semua obat mencukupi (hormati override sesi jika ada)
          final remoteStocks = <String, int>{};
          final nextStocks = <String, int>{};
          for (final entry in grouped.entries) {
            final snap = snapshots[entry.key]!;
            final data = snap.data();
            final remoteAvailable = snap.exists && data != null
                ? ((data['stock'] as num?)?.toInt() ?? 0)
                : 0;
            final available =
                overrideSnapshot[entry.key]?.stock ?? remoteAvailable;
            final medName = snap.exists && data != null
                ? (data['name']?.toString() ?? entry.value.medicineName)
                : entry.value.medicineName;

            if (!snap.exists || available < entry.value.quantity) {
              throw InsufficientStockException(
                medicineId: entry.key,
                medicineName: medName,
                requestedQty: entry.value.quantity,
                availableStock: available < 0 ? 0 : available,
              );
            }

            remoteStocks[entry.key] = remoteAvailable;
            nextStocks[entry.key] = available - entry.value.quantity;
          }

          // 3. Fase WRITE: kurangi stok semua obat sekaligus & buat dokumen order secara atomik
          for (final entry in nextStocks.entries) {
            if (entry.value != remoteStocks[entry.key]) {
              transaction.update(ref.doc(entry.key), {'stock': entry.value});
            }
          }

          if (orderToCreate != null) {
            final orderRef = FirebaseFirestore.instance
                .collection('orders')
                .doc(orderToCreate.id);
            transaction.set(orderRef, orderToCreate.toMap());
          }

          updatedStocks.addAll(nextStocks);
        });

        // Sinkronkan state lokal setelah transaksi Firestore berhasil commit
        final prevStocks = <String, int>{};
        for (final medId in updatedStocks.keys) {
          final m = getMedicineByIdSync(medId);
          if (m != null) prevStocks[medId] = m.stock;
          if (_overrideVersions[medId] == versionSnapshot[medId]) {
            _localMedicineOverrides.remove(medId);
          }
        }
        _applyLocalStockMap(updatedStocks, recordOverride: false);
        for (final entry in updatedStocks.entries) {
          final med = getMedicineByIdSync(entry.key);
          if (med != null) {
            _notifyIfLowStock(med, previousStock: prevStocks[entry.key]);
          }
        }
        return;
      } on InsufficientStockException {
        rethrow;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied' && e.code != 'unavailable') {
          rethrow;
        }
        debugPrint(
          '⚠️ Firestore transaction fallback ke lokal (${e.code}): ${e.message}',
        );
      }
    }

    // Fallback offline / unit test: tetap validasi semua item dulu (atomik all-or-nothing)
    final prevLocalStocks = <String, int>{};
    final nextLocalStocks = <String, int>{};
    for (final entry in grouped.entries) {
      final idx = _medicines.indexWhere((m) => m.id == entry.key);
      if (idx == -1) {
        throw InsufficientStockException(
          medicineId: entry.key,
          medicineName: entry.value.medicineName,
          requestedQty: entry.value.quantity,
          availableStock: 0,
        );
      }
      final current = _medicines[idx];
      if (current.stock < entry.value.quantity) {
        throw InsufficientStockException(
          medicineId: entry.key,
          medicineName: current.name,
          requestedQty: entry.value.quantity,
          availableStock: current.stock,
        );
      }
      prevLocalStocks[entry.key] = current.stock;
      nextLocalStocks[entry.key] = current.stock - entry.value.quantity;
    }

    _applyLocalStockMap(nextLocalStocks);
    for (final entry in nextLocalStocks.entries) {
      final med = getMedicineByIdSync(entry.key);
      if (med != null) {
        _notifyIfLowStock(med, previousStock: prevLocalStocks[entry.key]);
      }
    }
  }

  /// Kembalikan stok obat saat pesanan dibatalkan menggunakan Firestore Transaction.
  Future<void> restoreStockForOrder(List<CartItem> items) async {
    final grouped = _aggregateCartItems(items);
    if (grouped.isEmpty) return;

    final ref = _medicinesRef;
    if (ref != null) {
      final restoredStocks = <String, int>{};

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
        for (final entry in grouped.entries) {
          snapshots[entry.key] = await transaction.get(ref.doc(entry.key));
        }

        for (final entry in grouped.entries) {
          final snap = snapshots[entry.key]!;
          final data = snap.data();
          if (snap.exists && data != null) {
            final current = (data['stock'] as num?)?.toInt() ?? 0;
            final next = current + entry.value.quantity;
            transaction.update(ref.doc(entry.key), {'stock': next});
            restoredStocks[entry.key] = next;
          }
        }
      });

      _applyLocalStockMap(restoredStocks, recordOverride: false);
      return;
    }

    // Fallback offline / unit test
    final nextLocalStocks = <String, int>{};
    for (final entry in grouped.entries) {
      final idx = _medicines.indexWhere((m) => m.id == entry.key);
      if (idx != -1) {
        nextLocalStocks[entry.key] =
            _medicines[idx].stock + entry.value.quantity;
      }
    }
    _applyLocalStockMap(nextLocalStocks);
  }

  /// Helper untuk memperbarui stok di memori lokal (dipakai setelah transaction sukses).
  void applyLocalStockUpdates(
    Map<String, int> stockByMedicineId, {
    bool recordOverride = true,
  }) {
    _applyLocalStockMap(stockByMedicineId, recordOverride: recordOverride);
  }

  void _applyLocalStockMap(
    Map<String, int> stockByMedicineId, {
    bool recordOverride = true,
  }) {
    bool changed = false;
    for (final entry in stockByMedicineId.entries) {
      final idx = _medicines.indexWhere((m) => m.id == entry.key);
      if (idx != -1) {
        final current = _medicines[idx];
        final updated = Medicine.fromMap({
          ...current.toMap(),
          'stock': entry.value < 0 ? 0 : entry.value,
        });
        _medicines[idx] = updated;
        if (recordOverride) {
          _recordLocalMedicineOverride(updated);
        }
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  Future<void> deleteMedicine(String medicineId) async {
    _medicines.removeWhere((m) => m.id == medicineId);
    _localMedicineOverrides.remove(medicineId);
    _deletedMedicineIds.add(medicineId);
    notifyListeners();

    final ref = _medicinesRef;
    if (ref != null) {
      try {
        await ref.doc(medicineId).delete();
      } catch (e) {
        debugPrint('Firestore deleteMedicine error: $e');
      }
    }
  }

  // ─── Search Medicines ─────────────────────────────────────────────────────────
  Future<List<Medicine>> searchMedicines(String query) async {
    final all = await getMedicines();
    if (query.trim().isEmpty) return all;

    final q = query.trim().toLowerCase();
    return all.where((m) {
      return m.name.toLowerCase().contains(q) ||
          m.keywords.any((kw) => kw.toLowerCase().contains(q)) ||
          m.category.toLowerCase().contains(q);
    }).toList();
  }

  // ─── Filter by Category ───────────────────────────────────────────────────────
  Future<List<Medicine>> filterByCategory(String category) async {
    if (category == MedicineCategory.all) return getMedicines();

    return _medicines.where((m) => m.category == category).toList();
  }

  // ─── Search + Filter + Sort Combined ─────────────────────────────────────────
  List<Medicine> searchAndFilter({
    required List<Medicine> source,
    required String query,
    required String category,
    String? complaint,
    StockFilterOption stockFilter = StockFilterOption.all,
    MedicineSortOption sortOption = MedicineSortOption.defaultOrder,
  }) {
    var result = List<Medicine>.from(source);

    if (category != MedicineCategory.all) {
      result = result.where((m) => m.category == category).toList();
    }

    if (complaint != null && complaint.trim().isNotEmpty && complaint != 'Semua') {
      final c = complaint.trim().toLowerCase();
      result = result.where((m) {
        return m.indication.toLowerCase().contains(c) ||
            m.description.toLowerCase().contains(c) ||
            m.category.toLowerCase().contains(c) ||
            m.keywords.any((kw) => kw.toLowerCase().contains(c));
      }).toList();
    }

    switch (stockFilter) {
      case StockFilterOption.available:
        result = result.where((m) => m.stock > lowStockThreshold).toList();
        break;
      case StockFilterOption.lowStock:
        result = result
            .where((m) => m.stock > 0 && m.stock <= lowStockThreshold)
            .toList();
        break;
      case StockFilterOption.outOfStock:
        result = result.where((m) => m.stock <= 0).toList();
        break;
      case StockFilterOption.all:
        break;
    }

    if (query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      result = result.where((m) {
        return m.name.toLowerCase().contains(q) ||
            m.genericName.toLowerCase().contains(q) ||
            m.indication.toLowerCase().contains(q) ||
            m.keywords.any((kw) => kw.toLowerCase().contains(q)) ||
            m.category.toLowerCase().contains(q);
      }).toList();
    }

    switch (sortOption) {
      case MedicineSortOption.nameAsc:
        result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case MedicineSortOption.nameDesc:
        result.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
        break;
      case MedicineSortOption.priceAsc:
        result.sort((a, b) => a.price.compareTo(b.price));
        break;
      case MedicineSortOption.priceDesc:
        result.sort((a, b) => b.price.compareTo(a.price));
        break;
      case MedicineSortOption.stockAsc:
        result.sort((a, b) => a.stock.compareTo(b.stock));
        break;
      case MedicineSortOption.defaultOrder:
        break;
    }

    return result;
  }

  // ─── Get Popular Medicines ────────────────────────────────────────────────────
  Future<List<Medicine>> getPopularMedicines({int limit = 4}) async {
    if (_medicines.isEmpty) {
      await getMedicines();
    }
    final popular = _medicines.where((m) => m.stock > 0).take(limit).toList();
    return popular;
  }

  // ─── Get Medicines by Category ───────────────────────────────────────────────
  Future<List<Medicine>> getMedicinesByCategory(
    String category, {
    int limit = 4,
  }) async {
    if (category == MedicineCategory.all) {
      return _medicines.take(limit).toList();
    }
    return _medicines
        .where((m) => m.category == category)
        .take(limit)
        .toList();
  }

  // ─── Database Seeder (Upload Data Dummy ke Firestore) ────────────────────────
  Future<void> seedMedicinesToFirestore({bool overwrite = false}) async {
    final ref = _medicinesRef;
    if (ref == null) return;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final med in dummyMedicines) {
        final docRef = ref.doc(med.id);
        if (overwrite) {
          batch.set(docRef, med.toMap());
        } else {
          batch.set(docRef, med.toMap(), SetOptions(merge: true));
        }
      }
      await batch.commit();
      debugPrint(
          '✅ Berhasil seeding ${dummyMedicines.length} obat ke Firestore!');
    } catch (e) {
      debugPrint('❌ Gagal seeding obat ke Firestore: $e');
      rethrow;
    }
  }

  Future<void> seedIfEmpty() async {
    final ref = _medicinesRef;
    if (ref == null) return;
    try {
      final snapshot = await ref.limit(1).get();
      if (snapshot.docs.isEmpty) {
        debugPrint(
            'Koleksi medicines kosong di Firestore, memulai seeding...');
        await seedMedicinesToFirestore();
        notifyListeners();
      } else {
        await initFirestoreSync();
      }
    } catch (e) {
      debugPrint('seedIfEmpty check skipped: $e');
    }
  }
}

class _AggregatedItem {
  final String medicineId;
  final String medicineName;
  final int quantity;

  const _AggregatedItem({
    required this.medicineId,
    required this.medicineName,
    required this.quantity,
  });
}
