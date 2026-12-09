import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/interaction_data.dart';
import '../models/cart_item.dart';
import '../models/medicine.dart';

/// Hasil deteksi interaksi antara dua item di keranjang belanja.
class CartInteractionWarning {
  final CartItem item1;
  final CartItem item2;
  final DrugInteraction interaction;

  const CartInteractionWarning({
    required this.item1,
    required this.item2,
    required this.interaction,
  });

  InteractionLevel get level => interaction.level;
}

/// Service untuk mengakses & mengelola data interaksi obat di Cloud Firestore (`drug_interactions`).
/// Mendukung auto-seeding dari `dummyInteractions`, listener real-time, CRUD Admin,
/// fallback offline, dan deteksi otomatis antar item keranjang.
class InteractionService extends ChangeNotifier {
  static final InteractionService _instance = InteractionService._internal();
  factory InteractionService() => _instance;

  final List<DrugInteraction> _interactions =
      dummyInteractions.map((i) => i.copyWith(id: i.resolvedId)).toList();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _snapshotSub;

  InteractionService._internal() {
    initFirestoreSync();
  }

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _interactionsRef {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('drug_interactions');
    } catch (_) {
      return null;
    }
  }

  /// Daftar seluruh aturan interaksi obat yang aktif di memori.
  List<DrugInteraction> get interactions => List.unmodifiable(_interactions);

  void _startRealtimeListener(CollectionReference<Map<String, dynamic>> ref) {
    if (_snapshotSub != null) return;
    _snapshotSub = ref.snapshots().listen(
      (snapshot) {
        if (snapshot.docs.isEmpty) return;
        final loaded = snapshot.docs
            .map((doc) => DrugInteraction.fromMap(doc.data(), docId: doc.id))
            .toList();
        _interactions
          ..clear()
          ..addAll(loaded);
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('InteractionService snapshot listener notice: $error');
      },
    );
  }

  Future<void> initFirestoreSync() async {
    final ref = _interactionsRef;
    if (ref == null) return;

    try {
      final snapshot = await ref.get();
      if (snapshot.docs.isNotEmpty) {
        final loaded = snapshot.docs
            .map((doc) => DrugInteraction.fromMap(doc.data(), docId: doc.id))
            .toList();
        _interactions
          ..clear()
          ..addAll(loaded);
        notifyListeners();
      }
      _startRealtimeListener(ref);
    } catch (e) {
      debugPrint(
          'InteractionService initFirestoreSync notice (using local): $e');
    }
  }

  Future<List<DrugInteraction>> getInteractions() async {
    final ref = _interactionsRef;
    if (ref != null) {
      try {
        final snapshot = await ref.get();
        if (snapshot.docs.isNotEmpty) {
          final loaded = snapshot.docs
              .map((doc) => DrugInteraction.fromMap(doc.data(), docId: doc.id))
              .toList();
          _interactions
            ..clear()
            ..addAll(loaded);
          notifyListeners();
          return List.unmodifiable(_interactions);
        }
      } catch (e) {
        debugPrint('Firestore getInteractions error (using in-memory): $e');
      }
    }
    return List.unmodifiable(_interactions);
  }

  /// Mencari interaksi antara dua obat berdasarkan ID (dua arah).
  DrugInteraction? findInteraction(String id1, String id2) {
    if (id1.isEmpty || id2.isEmpty || id1 == id2) return null;
    for (final interaction in _interactions) {
      if (interaction.matchesPair(id1, id2)) {
        return interaction;
      }
    }
    return null;
  }

  /// Mengecek semua kombinasi pasangan unik obat di dalam keranjang belanja.
  /// Mengembalikan hanya interaksi yang berisiko (`level != InteractionLevel.none`),
  /// diurutkan dari tingkat paling berat (`severe` -> `moderate` -> `caution`).
  List<CartInteractionWarning> checkCartInteractions(
    List<CartItem> items, {
    Medicine? Function(String medicineId)? medicineLookup,
  }) {
    if (items.length < 2) return const [];

    final warnings = <CartInteractionWarning>[];
    final seenPairs = <String>{};

    for (var i = 0; i < items.length; i++) {
      for (var j = i + 1; j < items.length; j++) {
        final item1 = items[i];
        final item2 = items[j];
        if (item1.medicineId == item2.medicineId) continue;

        final pairIds = [item1.medicineId, item2.medicineId]..sort();
        final pairKey = '${pairIds[0]}__${pairIds[1]}';
        if (!seenPairs.add(pairKey)) continue;

        final match = findInteraction(item1.medicineId, item2.medicineId);
        if (match != null && match.level != InteractionLevel.none) {
          warnings.add(
            CartInteractionWarning(
              item1: item1,
              item2: item2,
              interaction: match,
            ),
          );
        }
      }
    }

    int weight(InteractionLevel level) {
      switch (level) {
        case InteractionLevel.severe:
          return 3;
        case InteractionLevel.moderate:
          return 2;
        case InteractionLevel.caution:
          return 1;
        case InteractionLevel.none:
          return 0;
      }
    }

    warnings.sort((a, b) => weight(b.level).compareTo(weight(a.level)));
    return warnings;
  }

  // ─── CRUD Admin ─────────────────────────────────────────────────────────────
  Future<DrugInteraction> addInteraction(DrugInteraction interaction) async {
    final newId = interaction.id.isNotEmpty
        ? interaction.id
        : 'int-${DateTime.now().millisecondsSinceEpoch}';
    final toSave = interaction.copyWith(id: newId);

    _interactions.insert(0, toSave);
    notifyListeners();

    final ref = _interactionsRef;
    if (ref != null) {
      try {
        await ref.doc(newId).set(toSave.toMap());
      } catch (e) {
        debugPrint('Firestore addInteraction error: $e');
      }
    }
    return toSave;
  }

  Future<void> updateInteraction(DrugInteraction updated) async {
    final docId = updated.resolvedId;
    final toSave = updated.copyWith(id: docId);
    final idx = _interactions.indexWhere((item) => item.resolvedId == docId);
    if (idx != -1) {
      _interactions[idx] = toSave;
    } else {
      _interactions.insert(0, toSave);
    }
    notifyListeners();

    final ref = _interactionsRef;
    if (ref != null) {
      try {
        await ref.doc(docId).set(toSave.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('Firestore updateInteraction error: $e');
      }
    }
  }

  Future<void> deleteInteraction(String interactionId) async {
    _interactions.removeWhere(
      (item) => item.id == interactionId || item.resolvedId == interactionId,
    );
    notifyListeners();

    final ref = _interactionsRef;
    if (ref != null) {
      try {
        await ref.doc(interactionId).delete();
      } catch (e) {
        debugPrint('Firestore deleteInteraction error: $e');
      }
    }
  }

  // ─── Auto-Seeding ───────────────────────────────────────────────────────────
  Future<void> seedInteractionsToFirestore({bool overwrite = false}) async {
    final ref = _interactionsRef;
    if (ref == null) return;

    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final raw in dummyInteractions) {
        final docId = raw.resolvedId;
        final item = raw.copyWith(id: docId);
        final docRef = ref.doc(docId);
        if (overwrite) {
          batch.set(docRef, item.toMap());
        } else {
          batch.set(docRef, item.toMap(), SetOptions(merge: true));
        }
      }
      await batch.commit();
      debugPrint(
          '✅ Berhasil seeding ${dummyInteractions.length} interaksi obat ke Firestore!');
    } catch (e) {
      debugPrint('❌ Gagal seeding interaksi obat ke Firestore: $e');
      rethrow;
    }
  }

  Future<void> seedIfEmpty() async {
    final ref = _interactionsRef;
    if (ref == null) return;

    try {
      final snapshot = await ref.limit(1).get();
      if (snapshot.docs.isEmpty) {
        debugPrint(
            'Koleksi drug_interactions kosong di Firestore, memulai seeding...');
        await seedInteractionsToFirestore();
        _startRealtimeListener(ref);
        notifyListeners();
      } else {
        await initFirestoreSync();
      }
    } catch (e) {
      debugPrint('InteractionService seedIfEmpty check skipped: $e');
    }
  }

  @override
  void dispose() {
    _snapshotSub?.cancel();
    _snapshotSub = null;
    super.dispose();
  }
}
