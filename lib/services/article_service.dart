import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/education_data.dart';

/// Service untuk mengakses & mengelola artikel edukasi obat dari Cloud Firestore (`articles`).
/// Mendukung auto-seeding dari `dummyArticles`, listener real-time, CRUD Admin, dan fallback offline.
class ArticleService extends ChangeNotifier {
  static final ArticleService _instance = ArticleService._internal();
  factory ArticleService() => _instance;

  final List<EducationArticle> _articles =
      List<EducationArticle>.from(dummyArticles);
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _snapshotSub;

  ArticleService._internal() {
    initFirestoreSync();
  }

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _articlesRef {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('articles');
    } catch (_) {
      return null;
    }
  }

  /// Daftar artikel yang selalu sinkron untuk UI reaktif.
  List<EducationArticle> get articles => List.unmodifiable(_articles);

  void _startRealtimeListener(CollectionReference<Map<String, dynamic>> ref) {
    if (_snapshotSub != null) return;
    _snapshotSub = ref.snapshots().listen(
      (snapshot) {
        if (snapshot.docs.isEmpty) return;
        final loaded = snapshot.docs
            .map((doc) => EducationArticle.fromMap(doc.data(), docId: doc.id))
            .toList();
        _articles
          ..clear()
          ..addAll(loaded);
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('ArticleService snapshot listener notice: $error');
      },
    );
  }

  Future<void> initFirestoreSync() async {
    final ref = _articlesRef;
    if (ref == null) return;

    try {
      final snapshot = await ref.get();
      if (snapshot.docs.isNotEmpty) {
        final loaded = snapshot.docs
            .map((doc) => EducationArticle.fromMap(doc.data(), docId: doc.id))
            .toList();
        _articles
          ..clear()
          ..addAll(loaded);
        notifyListeners();
      }
      _startRealtimeListener(ref);
    } catch (e) {
      debugPrint('ArticleService initFirestoreSync notice (using local): $e');
    }
  }

  Future<List<EducationArticle>> getArticles() async {
    final ref = _articlesRef;
    if (ref != null) {
      try {
        final snapshot = await ref.get();
        if (snapshot.docs.isNotEmpty) {
          final loaded = snapshot.docs
              .map((doc) => EducationArticle.fromMap(doc.data(), docId: doc.id))
              .toList();
          _articles
            ..clear()
            ..addAll(loaded);
          notifyListeners();
          return List.unmodifiable(_articles);
        }
      } catch (e) {
        debugPrint('Firestore getArticles error (using in-memory): $e');
      }
    }
    return List.unmodifiable(_articles);
  }

  EducationArticle? getArticleByIdSync(String id) {
    try {
      return _articles.firstWhere((a) => a.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<EducationArticle?> getArticleById(String id) async {
    final local = getArticleByIdSync(id);
    if (local != null) return local;

    final ref = _articlesRef;
    if (ref != null) {
      try {
        final doc = await ref.doc(id).get();
        if (doc.exists && doc.data() != null) {
          return EducationArticle.fromMap(doc.data()!, docId: doc.id);
        }
      } catch (e) {
        debugPrint('Firestore getArticleById error: $e');
      }
    }
    return null;
  }

  List<EducationArticle> searchArticles(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_articles);
    return _articles
        .where(
          (a) =>
              a.title.toLowerCase().contains(q) ||
              a.category.toLowerCase().contains(q) ||
              a.summary.toLowerCase().contains(q),
        )
        .toList();
  }

  // ─── CRUD Admin ─────────────────────────────────────────────────────────────
  Future<EducationArticle> addArticle(EducationArticle article) async {
    final newId = article.id.isNotEmpty
        ? article.id
        : 'art-${DateTime.now().millisecondsSinceEpoch}';
    final toSave = article.copyWith(id: newId);

    _articles.insert(0, toSave);
    notifyListeners();

    final ref = _articlesRef;
    if (ref != null) {
      try {
        await ref.doc(newId).set(toSave.toMap());
      } catch (e) {
        debugPrint('Firestore addArticle error: $e');
      }
    }
    return toSave;
  }

  Future<void> updateArticle(EducationArticle updated) async {
    final idx = _articles.indexWhere((a) => a.id == updated.id);
    if (idx != -1) {
      _articles[idx] = updated;
    } else {
      _articles.insert(0, updated);
    }
    notifyListeners();

    final ref = _articlesRef;
    if (ref != null) {
      try {
        await ref
            .doc(updated.id)
            .set(updated.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('Firestore updateArticle error: $e');
      }
    }
  }

  Future<void> deleteArticle(String articleId) async {
    _articles.removeWhere((a) => a.id == articleId);
    notifyListeners();

    final ref = _articlesRef;
    if (ref != null) {
      try {
        await ref.doc(articleId).delete();
      } catch (e) {
        debugPrint('Firestore deleteArticle error: $e');
      }
    }
  }

  // ─── Auto-Seeding ───────────────────────────────────────────────────────────
  Future<void> seedArticlesToFirestore({bool overwrite = false}) async {
    final ref = _articlesRef;
    if (ref == null) return;

    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final article in dummyArticles) {
        final docRef = ref.doc(article.id);
        if (overwrite) {
          batch.set(docRef, article.toMap());
        } else {
          batch.set(docRef, article.toMap(), SetOptions(merge: true));
        }
      }
      await batch.commit();
      debugPrint(
          '✅ Berhasil seeding ${dummyArticles.length} artikel ke Firestore!');
    } catch (e) {
      debugPrint('❌ Gagal seeding artikel ke Firestore: $e');
      rethrow;
    }
  }

  Future<void> seedIfEmpty() async {
    final ref = _articlesRef;
    if (ref == null) return;

    try {
      final snapshot = await ref.limit(1).get();
      if (snapshot.docs.isEmpty) {
        debugPrint('Koleksi articles kosong di Firestore, memulai seeding...');
        await seedArticlesToFirestore();
        _startRealtimeListener(ref);
        notifyListeners();
      } else {
        await initFirestoreSync();
      }
    } catch (e) {
      debugPrint('ArticleService seedIfEmpty check skipped: $e');
    }
  }

  @override
  void dispose() {
    _snapshotSub?.cancel();
    _snapshotSub = null;
    super.dispose();
  }
}
