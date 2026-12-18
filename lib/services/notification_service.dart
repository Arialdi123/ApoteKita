import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../models/medicine.dart';
import '../models/notification.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import 'local_notification_service.dart';

/// Service pengelola notifikasi in-app real-time berbasis koleksi Firestore `notifications`.
/// Mendukung isolasi per `userId`, stream badge unread count real-time, serta fallback offline.
class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  NotificationService._internal();

  final List<AppNotification> _notifications = [];
  final List<AppNotification> _offlineStore = [];
  final Set<String> _knownNotificationIds = {};
  bool _initialSnapshotDone = false;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notifSub;
  String? _activeUserId;
  int _sessionEpoch = 0;

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _notificationsRef {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('notifications');
    } catch (_) {
      return null;
    }
  }

  /// Daftar notifikasi milik user yang sedang login (terurut dari terbaru).
  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  /// Jumlah notifikasi belum dibaca untuk user aktif.
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  void _sortDesc(List<AppNotification> list) {
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Mengatur sesi notifikasi sesuai user aktif saat login/logout/pindah akun.
  Future<void> setUserSession(String? userId) async {
    final epoch = ++_sessionEpoch;
    final oldSub = _notifSub;
    _notifSub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }

    _notifications.clear();
    _knownNotificationIds.clear();
    _initialSnapshotDone = false;

    if (userId == null || userId.isEmpty) {
      _activeUserId = null;
      notifyListeners();
      return;
    }

    _activeUserId = userId;
    final offlineForUser = _offlineStore
        .where((n) => n.userId == userId)
        .toList();
    _notifications.addAll(offlineForUser);
    for (final n in offlineForUser) {
      _knownNotificationIds.add(n.id);
    }
    _sortDesc(_notifications);
    notifyListeners();

    final ref = _notificationsRef;
    if (ref == null) return;

    _notifSub = ref
        .where('userId', isEqualTo: userId)
        .snapshots()
        .listen(
      (snapshot) {
        if (epoch != _sessionEpoch) return;
        final loaded = snapshot.docs
            .map((doc) => AppNotification.fromMap(doc.data(), docId: doc.id))
            .toList();
        _sortDesc(loaded);

        if (!_initialSnapshotDone) {
          _initialSnapshotDone = true;
          for (final n in loaded) {
            _knownNotificationIds.add(n.id);
          }
        } else {
          for (final n in loaded) {
            if (_knownNotificationIds.add(n.id) &&
                !n.isRead &&
                n.type != NotificationTypes.reminder) {
              unawaited(LocalNotificationService().showAppNotification(n));
            }
          }
        }

        _notifications
          ..clear()
          ..addAll(loaded);

        _offlineStore.removeWhere((n) => n.userId == userId);
        _offlineStore.addAll(loaded);
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('NotificationService snapshot listener notice: $error');
      },
    );
  }

  /// Stream real-time jumlah notifikasi belum dibaca untuk badge AppBar.
  Stream<int> unreadCountStream() {
    final userId = _activeUserId;
    if (userId == null || userId.isEmpty) {
      return Stream.value(0);
    }

    final ref = _notificationsRef;
    if (ref == null) {
      return Stream.value(unreadCount);
    }

    return ref
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length)
        .handleError((Object error) {
      debugPrint('NotificationService unreadCountStream error: $error');
      return unreadCount;
    });
  }

  /// Membuat dokumen notifikasi baru di Firestore (dan memori lokal).
  Future<AppNotification> createNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
    String? referenceId,
  }) async {
    final now = DateTime.now();
    final id = 'NTF-${now.microsecondsSinceEpoch}';
    final notification = AppNotification(
      id: id,
      userId: userId,
      title: title,
      body: body,
      type: type,
      isRead: false,
      createdAt: now,
      referenceId: referenceId,
    );

    _offlineStore.insert(0, notification);
    if (_activeUserId == userId) {
      _knownNotificationIds.add(id);
      _notifications.insert(0, notification);
      _sortDesc(_notifications);
      notifyListeners();
      if (type != NotificationTypes.reminder) {
        unawaited(LocalNotificationService().showAppNotification(notification));
      }
    }

    final ref = _notificationsRef;
    if (ref != null) {
      try {
        await ref.doc(id).set(notification.toMap());
      } catch (e) {
        debugPrint('Firestore createNotification error: $e');
      }
    }

    return notification;
  }

  /// Mengirim notifikasi stok menipis (<= 20) ke seluruh akun Admin & Pegawai.
  Future<void> notifyLowStockForAdminsAndStaff(Medicine medicine) async {
    final recipientIds = <String>{};

    for (final user in AuthService().allUsers) {
      if (user.role == UserRole.admin || user.role == UserRole.pegawai) {
        recipientIds.add(user.id);
      }
    }

    if (_isFirebaseReady) {
      try {
        final staffSnap = await FirebaseFirestore.instance
            .collection('staff_recipients')
            .where('role', whereIn: ['admin', 'pegawai']).get();
        for (final doc in staffSnap.docs) {
          recipientIds.add(doc.id);
        }
      } catch (e) {
        debugPrint('NotificationService fetch staff_recipients notice: $e');
      }
    }

    final title = medicine.stock <= 0
        ? 'Stok Obat Habis: ${medicine.name}'
        : 'Stok Obat Menipis: ${medicine.name}';
    final body = medicine.stock <= 0
        ? 'Stok ${medicine.name} sudah habis (0). Segera lakukan restock.'
        : 'Sisa stok ${medicine.name} tinggal ${medicine.stock} unit. Segera lakukan restock.';

    for (final uid in recipientIds) {
      await createNotification(
        userId: uid,
        title: title,
        body: body,
        type: NotificationTypes.lowStock,
        referenceId: medicine.id,
      );
    }
  }

  /// Menandai satu notifikasi sebagai sudah dibaca.
  Future<void> markAsRead(String notificationId) async {
    var updated = false;
    for (final n in _notifications) {
      if (n.id == notificationId && !n.isRead) {
        n.isRead = true;
        updated = true;
      }
    }
    for (final n in _offlineStore) {
      if (n.id == notificationId) {
        n.isRead = true;
      }
    }
    if (updated) {
      notifyListeners();
    }

    final ref = _notificationsRef;
    if (ref != null) {
      try {
        await ref.doc(notificationId).set(
          {'isRead': true},
          SetOptions(merge: true),
        );
      } catch (e) {
        debugPrint('Firestore markAsRead error: $e');
      }
    }
  }

  /// Menandai seluruh notifikasi user aktif sebagai sudah dibaca.
  Future<void> markAllAsRead() async {
    final unread = _notifications.where((n) => !n.isRead).toList();
    if (unread.isEmpty) return;

    for (final n in unread) {
      n.isRead = true;
    }
    for (final n in _offlineStore) {
      if (n.userId == _activeUserId) {
        n.isRead = true;
      }
    }
    notifyListeners();

    final ref = _notificationsRef;
    if (ref != null) {
      try {
        final batch = FirebaseFirestore.instance.batch();
        for (final n in unread) {
          batch.set(ref.doc(n.id), {'isRead': true}, SetOptions(merge: true));
        }
        await batch.commit();
      } catch (e) {
        debugPrint('Firestore markAllAsRead error: $e');
      }
    }
  }

  /// Mengambil daftar notifikasi milik user tertentu (berguna untuk verifikasi isolasi).
  List<AppNotification> getOfflineNotificationsForUser(String userId) {
    final items = _offlineStore.where((n) => n.userId == userId).toList();
    _sortDesc(items);
    return items;
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    _notifSub = null;
    super.dispose();
  }
}
