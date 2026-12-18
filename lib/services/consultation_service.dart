import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/consultation.dart';
import '../models/notification.dart';
import 'notification_service.dart';

/// Service terpadu untuk Validasi Resep & Chat Konsultasi Apoteker.
/// Menggunakan listener real-time `.snapshots()` ke Cloud Firestore
/// ('prescriptions' & 'consultations') dengan fallback offline in-memory.
class ConsultationService extends ChangeNotifier {
  static final ConsultationService _instance = ConsultationService._internal();
  factory ConsultationService() => _instance;

  final List<PrescriptionRequest> _prescriptions = [];
  final List<ConsultationThread> _threads = [];

  final List<PrescriptionRequest> _offlinePrescriptions = [];
  final List<ConsultationThread> _offlineThreads = [];

  final Map<String, PrescriptionRequest> _localPrescriptionOverrides = {};
  final Map<String, int> _prescOverrideVersions = {};
  final Map<String, ConsultationThread> _localThreadOverrides = {};
  final Map<String, int> _threadOverrideVersions = {};

  String? _activeUserId;
  bool _isApotekerOrAdmin = false;
  int _sessionEpoch = 0;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _prescriptionsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _consultationsSub;

  PrescriptionRequest _clonePrescription(PrescriptionRequest p) {
    return PrescriptionRequest(
      id: p.id,
      userId: p.userId,
      userName: p.userName,
      doctorName: p.doctorName,
      clinicName: p.clinicName,
      notes: p.notes,
      requestedMedicineIds: List<String>.from(p.requestedMedicineIds),
      approvedMedicineIds: List<String>.from(p.approvedMedicineIds),
      pharmacistNote: p.pharmacistNote,
      validatedBy: p.validatedBy,
      status: p.status,
      createdAt: p.createdAt,
      isOrdered: p.isOrdered,
      imageUrl: p.imageUrl,
      imageBase64: p.imageBase64,
      customTotalPrice: p.customTotalPrice,
      prescriptionItemsSummary: p.prescriptionItemsSummary,
    );
  }

  ConsultationThread _cloneThread(ConsultationThread t) {
    return ConsultationThread(
      id: t.id,
      userId: t.userId,
      userName: t.userName,
      topic: t.topic,
      isResolved: t.isResolved,
      updatedAt: t.updatedAt,
      messages: List<ChatMessage>.from(t.messages),
    );
  }

  void _recordPrescriptionOverride(PrescriptionRequest req) {
    final cloned = _clonePrescription(req);
    _localPrescriptionOverrides[req.id] = cloned;
    _prescOverrideVersions[req.id] =
        (_prescOverrideVersions[req.id] ?? 0) + 1;

    final offIdx = _offlinePrescriptions.indexWhere((p) => p.id == req.id);
    if (offIdx != -1) {
      _offlinePrescriptions[offIdx] = _clonePrescription(cloned);
    } else {
      _offlinePrescriptions.insert(0, _clonePrescription(cloned));
    }
  }

  void _recordThreadOverride(ConsultationThread thread) {
    final cloned = _cloneThread(thread);
    _localThreadOverrides[thread.id] = cloned;
    _threadOverrideVersions[thread.id] =
        (_threadOverrideVersions[thread.id] ?? 0) + 1;

    final offIdx = _offlineThreads.indexWhere((t) => t.id == thread.id);
    if (offIdx != -1) {
      _offlineThreads[offIdx] = _cloneThread(cloned);
    } else {
      _offlineThreads.insert(0, _cloneThread(cloned));
    }
  }

  List<PrescriptionRequest> _applyPrescriptionOverrides(
    List<PrescriptionRequest> source, {
    String? filterUserId,
  }) {
    if (_localPrescriptionOverrides.isEmpty) {
      final copy = List<PrescriptionRequest>.from(source);
      copy.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return copy;
    }
    final merged = <PrescriptionRequest>[];
    final seen = <String>{};
    for (final item in source) {
      final ov = _localPrescriptionOverrides[item.id];
      merged.add(ov != null ? _clonePrescription(ov) : item);
      seen.add(item.id);
    }
    for (final ov in _localPrescriptionOverrides.values) {
      if (seen.contains(ov.id)) continue;
      if (filterUserId != null && ov.userId != filterUserId) continue;
      merged.add(_clonePrescription(ov));
    }
    merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return merged;
  }

  ConsultationThread _mergeThreadMessages(
    ConsultationThread remote,
    ConsultationThread local,
  ) {
    final byId = <String, ChatMessage>{};
    for (final m in remote.messages) {
      byId[m.id] = m;
    }
    for (final m in local.messages) {
      byId[m.id] = m;
    }
    final combined = byId.values.toList()
      ..sort((a, b) => a.sentAt.compareTo(b.sentAt));
    final latestUpdated = remote.updatedAt.isAfter(local.updatedAt)
        ? remote.updatedAt
        : local.updatedAt;
    return ConsultationThread(
      id: remote.id,
      userId: remote.userId,
      userName: remote.userName,
      topic: remote.topic,
      isResolved: local.updatedAt.isAfter(remote.updatedAt)
          ? local.isResolved
          : remote.isResolved,
      updatedAt: latestUpdated,
      messages: combined,
    );
  }

  List<ConsultationThread> _applyThreadOverrides(
    List<ConsultationThread> source, {
    String? filterUserId,
  }) {
    if (_localThreadOverrides.isEmpty) {
      final copy = source.map(_cloneThread).toList();
      copy.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return copy;
    }
    final merged = <ConsultationThread>[];
    final seen = <String>{};
    for (final remote in source) {
      final ov = _localThreadOverrides[remote.id];
      merged.add(
        ov != null ? _mergeThreadMessages(remote, ov) : _cloneThread(remote),
      );
      seen.add(remote.id);
    }
    for (final ov in _localThreadOverrides.values) {
      if (seen.contains(ov.id)) continue;
      if (filterUserId != null && ov.userId != filterUserId) continue;
      merged.add(_cloneThread(ov));
    }
    merged.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return merged;
  }

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _prescriptionsRef {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('prescriptions');
    } catch (_) {
      return null;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _consultationsRef {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('consultations');
    } catch (_) {
      return null;
    }
  }

  ConsultationService._internal() {
    _seedInitialData();
  }

  void _seedInitialData() {
    final now = DateTime.now();
    _offlinePrescriptions.addAll([
      PrescriptionRequest(
        id: 'RSP-2026-001',
        userId: 'dev-001',
        userName: 'User ApoteKita',
        doctorName: 'dr. Hendra Wijaya, Sp.PD',
        clinicName: 'Klinik Pratama Sehat',
        notes:
            'Demam 2 hari disertai batuk berdahak. Mohon validasi Paracetamol & OBH Combi.',
        requestedMedicineIds: ['med-001', 'med-003'],
        approvedMedicineIds: ['med-001', 'med-003'],
        status: PrescriptionStatus.pending,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      PrescriptionRequest(
        id: 'RSP-2026-002',
        userId: 'dev-001',
        userName: 'User ApoteKita',
        doctorName: 'dr. Clara Kusuma',
        clinicName: 'RS Mitra Keluarga',
        notes: 'Keluhan maag & nyeri ulu hati setelah makan pedas.',
        requestedMedicineIds: ['med-007'],
        approvedMedicineIds: ['med-007'],
        pharmacistNote: 'Diminum 30 menit sebelum makan, kunyah hingga halus.',
        validatedBy: 'apt. Siti Rahma, S.Farm.',
        status: PrescriptionStatus.approved,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ]);

    _offlineThreads.add(
      ConsultationThread(
        id: 'CHAT-001',
        userId: 'dev-001',
        userName: 'User ApoteKita',
        topic: 'Aturan minum Paracetamol & Vitamin C',
        updatedAt: now.subtract(const Duration(minutes: 25)),
        messages: [
          ChatMessage(
            id: 'msg-1',
            senderId: 'dev-001',
            senderName: 'User ApoteKita',
            senderRole: 'user',
            text:
                'Selamat pagi Kak Apoteker, apakah Paracetamol boleh diminum bersamaan dengan Vitamin C setelah makan?',
            sentAt: now.subtract(const Duration(minutes: 30)),
          ),
          ChatMessage(
            id: 'msg-2',
            senderId: 'staff-apoteker-01',
            senderName: 'apt. Siti Rahma, S.Farm.',
            senderRole: 'apoteker',
            text:
                'Selamat pagi! Boleh sekali, Paracetamol dan Vitamin C aman dikonsumsi bersamaan sesudah makan. Pastikan minum air putih yang cukup ya.',
            sentAt: now.subtract(const Duration(minutes: 25)),
          ),
        ],
      ),
    );

    _prescriptions.addAll(_offlinePrescriptions);
    _threads.addAll(_offlineThreads);
  }

  /// Seed koleksi awal ke Firestore jika masih kosong.
  Future<void> seedIfEmpty() async {
    final presRef = _prescriptionsRef;
    final chatRef = _consultationsRef;
    if (presRef == null || chatRef == null) return;

    try {
      final presSnap = await presRef.limit(1).get();
      if (presSnap.docs.isEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (final p in _offlinePrescriptions) {
          batch.set(presRef.doc(p.id), p.toMap(), SetOptions(merge: true));
        }
        await batch.commit();
        debugPrint(
          '✅ Berhasil seeding ${_offlinePrescriptions.length} resep awal ke Firestore!',
        );
      }

      final chatSnap = await chatRef.limit(1).get();
      if (chatSnap.docs.isEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (final t in _offlineThreads) {
          batch.set(chatRef.doc(t.id), t.toMap(), SetOptions(merge: true));
        }
        await batch.commit();
        debugPrint(
          '✅ Berhasil seeding ${_offlineThreads.length} thread konsultasi awal ke Firestore!',
        );
      }
    } catch (e) {
      debugPrint('ConsultationService seedIfEmpty notice: $e');
    }
  }

  String? _resolveUserId([String? explicitUserId]) {
    if (explicitUserId != null && explicitUserId.isNotEmpty) {
      return explicitUserId;
    }
    if (_isFirebaseReady) {
      try {
        final fbUid = fb_auth.FirebaseAuth.instance.currentUser?.uid;
        if (fbUid != null && fbUid.isNotEmpty) {
          return fbUid;
        }
      } catch (_) {}
    }
    return _activeUserId;
  }

  /// Batalkan seluruh StreamSubscription aktif secara sinkron.
  void _cancelSubscriptions() {
    final oldPres = _prescriptionsSub;
    final oldChat = _consultationsSub;
    _prescriptionsSub = null;
    _consultationsSub = null;
    if (oldPres != null) unawaited(oldPres.cancel());
    if (oldChat != null) unawaited(oldChat.cancel());
  }

  /// Atur sesi aktif saat login/logout/pindah akun dan pasang listener real-time `.snapshots()`.
  /// Membersihkan data & subscription sebelumnya agar tidak ada duplikasi atau kebocoran data.
  Future<void> setUserSession({
    required String? userId,
    bool isApotekerOrAdmin = false,
  }) async {
    final epoch = ++_sessionEpoch;
    _cancelSubscriptions();

    _prescriptions.clear();
    _threads.clear();

    if (userId == null || userId.isEmpty) {
      _activeUserId = null;
      _isApotekerOrAdmin = false;
      notifyListeners();
      return;
    }

    _activeUserId = userId;
    _isApotekerOrAdmin = isApotekerOrAdmin;

    final presRef = _prescriptionsRef;
    final chatRef = _consultationsRef;

    if (presRef == null || chatRef == null) {
      // Fallback offline / unit test (sinkron tanpa duplikasi)
      _loadOfflineFallback(userId, isApotekerOrAdmin);
      notifyListeners();
      return;
    }

    // Muat fallback lokal terlebih dahulu jika offline/menunggu snapshot pertama
    _loadOfflineFallback(userId, isApotekerOrAdmin);
    notifyListeners();

    final Query<Map<String, dynamic>> presQuery = isApotekerOrAdmin
        ? presRef
        : presRef.where('userId', isEqualTo: userId);

    final Query<Map<String, dynamic>> chatQuery = isApotekerOrAdmin
        ? chatRef
        : chatRef.where('userId', isEqualTo: userId);

    _prescriptionsSub = presQuery.snapshots().listen(
      (snapshot) {
        if (epoch != _sessionEpoch) return;
        if (snapshot.docs.isEmpty && isApotekerOrAdmin) {
          unawaited(seedIfEmpty());
        }
        final remote = snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return PrescriptionRequest.fromMap(data);
        }).toList();
        final effective = _applyPrescriptionOverrides(
          remote,
          filterUserId: isApotekerOrAdmin ? null : userId,
        );

        _prescriptions
          ..clear()
          ..addAll(effective);
        notifyListeners();
      },
      onError: (e) {
        debugPrint('ConsultationService prescriptions stream notice: $e');
      },
    );

    _consultationsSub = chatQuery.snapshots().listen(
      (snapshot) {
        if (epoch != _sessionEpoch) return;
        if (snapshot.docs.isEmpty && isApotekerOrAdmin) {
          unawaited(seedIfEmpty());
        }
        final remote = snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return ConsultationThread.fromMap(data);
        }).toList();
        final effective = _applyThreadOverrides(
          remote,
          filterUserId: isApotekerOrAdmin ? null : userId,
        );

        _threads
          ..clear()
          ..addAll(effective);
        notifyListeners();
      },
      onError: (e) {
        debugPrint('ConsultationService consultations stream notice: $e');
      },
    );
  }

  void _loadOfflineFallback(String userId, bool isApotekerOrAdmin) {
    final basePresc = isApotekerOrAdmin
        ? _offlinePrescriptions
        : _offlinePrescriptions.where((p) => p.userId == userId).toList();
    final baseThreads = isApotekerOrAdmin
        ? _offlineThreads
        : _offlineThreads.where((t) => t.userId == userId).toList();

    _prescriptions
      ..clear()
      ..addAll(
        _applyPrescriptionOverrides(
          basePresc,
          filterUserId: isApotekerOrAdmin ? null : userId,
        ),
      );
    _threads
      ..clear()
      ..addAll(
        _applyThreadOverrides(
          baseThreads,
          filterUserId: isApotekerOrAdmin ? null : userId,
        ),
      );
  }

  /// Sinkronkan ulang listener real-time (misal dipanggil dari tombol refresh dashboard).
  Future<void> initFirestoreSync() async {
    final uid = _resolveUserId();
    if (uid == null || uid.isEmpty) {
      await seedIfEmpty();
      return;
    }
    await setUserSession(
      userId: uid,
      isApotekerOrAdmin: _isApotekerOrAdmin,
    );
  }

  @override
  void dispose() {
    _cancelSubscriptions();
    super.dispose();
  }

  // ─── Prescriptions ──────────────────────────────────────────────────────────
  List<PrescriptionRequest> get prescriptions =>
      List.unmodifiable(_prescriptions);

  List<PrescriptionRequest> getPrescriptionsForUser(String userId) {
    return _prescriptions.where((p) => p.userId == userId).toList();
  }

  int get pendingPrescriptionCount => _prescriptions
      .where((p) => p.status == PrescriptionStatus.pending)
      .length;

  Future<PrescriptionRequest> submitPrescription({
    required String userId,
    required String userName,
    required String doctorName,
    required String clinicName,
    required String notes,
    required List<String> requestedMedicineIds,
    String? imageUrl,
    String? imageBase64,
  }) async {
    final now = DateTime.now();
    final id =
        'RSP-${now.year}-${(now.millisecondsSinceEpoch % 100000).toString().padLeft(5, '0')}';

    final req = PrescriptionRequest(
      id: id,
      userId: userId,
      userName: userName,
      doctorName: doctorName.trim(),
      clinicName: clinicName.trim(),
      notes: notes.trim(),
      requestedMedicineIds: requestedMedicineIds,
      approvedMedicineIds: List<String>.from(requestedMedicineIds),
      status: PrescriptionStatus.pending,
      createdAt: now,
      imageUrl: imageUrl,
      imageBase64: imageBase64,
    );

    _recordPrescriptionOverride(req);
    final version = _prescOverrideVersions[req.id];
    _prescriptions.removeWhere((p) => p.id == req.id);
    _prescriptions.insert(0, req);
    notifyListeners();

    final presRef = _prescriptionsRef;
    if (presRef != null) {
      try {
        await presRef.doc(req.id).set(req.toMap());
        if (_prescOverrideVersions[req.id] == version) {
          _localPrescriptionOverrides.remove(req.id);
        }
      } catch (e) {
        debugPrint('Failed to save prescription to Firestore: $e');
      }
    }

    return req;
  }

  Future<void> validatePrescription({
    required String id,
    required PrescriptionStatus status,
    required List<String> approvedMedicineIds,
    required String pharmacistNote,
    required String pharmacistName,
    int? customTotalPrice,
    String? prescriptionItemsSummary,
  }) async {
    var idx = _prescriptions.indexWhere((p) => p.id == id);
    if (idx == -1) {
      final offlineIdx = _offlinePrescriptions.indexWhere((p) => p.id == id);
      if (offlineIdx != -1) {
        _prescriptions.insert(
          0,
          _clonePrescription(_offlinePrescriptions[offlineIdx]),
        );
        idx = 0;
      } else {
        return;
      }
    }

    final item = _prescriptions[idx];
    item.status = status;
    item.approvedMedicineIds = approvedMedicineIds;
    item.pharmacistNote = pharmacistNote.trim();
    item.validatedBy = pharmacistName;
    if (customTotalPrice != null && customTotalPrice > 0) {
      item.customTotalPrice = customTotalPrice;
    }
    if (prescriptionItemsSummary != null &&
        prescriptionItemsSummary.trim().isNotEmpty) {
      item.prescriptionItemsSummary = prescriptionItemsSummary.trim();
    }
    _recordPrescriptionOverride(item);
    final version = _prescOverrideVersions[id];
    notifyListeners();

    final presRef = _prescriptionsRef;
    if (presRef != null) {
      unawaited(
        presRef
            .doc(id)
            .set(item.toMap(), SetOptions(merge: true))
            .then((_) {
              if (_prescOverrideVersions[id] == version) {
                _localPrescriptionOverrides.remove(id);
              }
            })
            .catchError((e) {
              debugPrint('Failed to update prescription in Firestore: $e');
            }),
      );
    }

    if (status == PrescriptionStatus.approved ||
        status == PrescriptionStatus.rejected) {
      final isApproved = status == PrescriptionStatus.approved;
      final noteSuffix = item.pharmacistNote.isNotEmpty
          ? ' Catatan apoteker: ${item.pharmacistNote}'
          : '';
      unawaited(
        NotificationService().createNotification(
          userId: item.userId,
          title: isApproved ? 'Resep Disetujui' : 'Resep Ditolak',
          body: isApproved
              ? 'Resep ${item.id} telah disetujui oleh $pharmacistName.$noteSuffix'
              : 'Resep ${item.id} ditolak oleh $pharmacistName.$noteSuffix',
          type: NotificationTypes.prescription,
          referenceId: item.id,
        ),
      );
    }
  }

  Future<void> markPrescriptionOrdered(String id) async {
    final idx = _prescriptions.indexWhere((p) => p.id == id);
    if (idx == -1) return;
    _prescriptions[idx].isOrdered = true;
    _recordPrescriptionOverride(_prescriptions[idx]);
    final version = _prescOverrideVersions[id];
    notifyListeners();

    final presRef = _prescriptionsRef;
    if (presRef != null) {
      unawaited(
        presRef
            .doc(id)
            .set({'isOrdered': true}, SetOptions(merge: true))
            .then((_) {
              if (_prescOverrideVersions[id] == version) {
                _localPrescriptionOverrides.remove(id);
              }
            })
            .catchError((e) {
              debugPrint('Failed to mark prescription ordered: $e');
            }),
      );
    }
  }

  // ─── Consultations (Chat) ───────────────────────────────────────────────────
  List<ConsultationThread> get threads => List.unmodifiable(_threads);

  List<ConsultationThread> getThreadsForUser(String userId) {
    return _threads.where((t) => t.userId == userId).toList();
  }

  int get activeThreadCount => _threads.where((t) => !t.isResolved).length;

  ConsultationThread? getThreadById(String id) {
    try {
      return _threads.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<ConsultationThread> createThread({
    required String userId,
    required String userName,
    required String topic,
    required String firstMessage,
  }) async {
    final now = DateTime.now();
    final id = 'CHAT-${(now.millisecondsSinceEpoch % 1000000)}';
    final msg = ChatMessage(
      id: 'msg-${now.millisecondsSinceEpoch}',
      senderId: userId,
      senderName: userName,
      senderRole: 'user',
      text: firstMessage.trim(),
      sentAt: now,
    );
    final thread = ConsultationThread(
      id: id,
      userId: userId,
      userName: userName,
      topic: topic.trim(),
      updatedAt: now,
      messages: [msg],
    );

    _recordThreadOverride(thread);
    final version = _threadOverrideVersions[thread.id];
    _threads.removeWhere((t) => t.id == thread.id);
    _threads.insert(0, thread);
    notifyListeners();

    final chatRef = _consultationsRef;
    if (chatRef != null) {
      try {
        await chatRef.doc(thread.id).set(thread.toMap());
        if (_threadOverrideVersions[thread.id] == version) {
          _localThreadOverrides.remove(thread.id);
        }
      } catch (e) {
        debugPrint('Failed to save consultation thread: $e');
      }
    }

    return thread;
  }

  Future<void> sendMessage({
    required String threadId,
    required String senderId,
    required String senderName,
    required String senderRole,
    required String text,
  }) async {
    if (text.trim().isEmpty) return;
    final idx = _threads.indexWhere((t) => t.id == threadId);
    if (idx == -1) return;

    final now = DateTime.now();
    final msg = ChatMessage(
      id: 'msg-${now.microsecondsSinceEpoch}',
      senderId: senderId,
      senderName: senderName,
      senderRole: senderRole,
      text: text.trim(),
      sentAt: now,
    );

    final thread = _threads[idx];
    thread.messages.add(msg);
    thread.updatedAt = now;
    if (senderRole == 'user') {
      thread.isResolved = false;
    }
    _recordThreadOverride(thread);
    final version = _threadOverrideVersions[threadId];
    _threads.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    notifyListeners();

    final chatRef = _consultationsRef;
    if (chatRef != null) {
      try {
        await chatRef.doc(threadId).update({
          'messages': thread.messages.map((m) => m.toMap()).toList(),
          'updatedAt': now.toIso8601String(),
          if (senderRole == 'user') 'isResolved': false,
        });
        if (_threadOverrideVersions[threadId] == version) {
          _localThreadOverrides.remove(threadId);
        }
      } catch (_) {
        try {
          await chatRef
              .doc(threadId)
              .set(thread.toMap(), SetOptions(merge: true));
          if (_threadOverrideVersions[threadId] == version) {
            _localThreadOverrides.remove(threadId);
          }
        } catch (e) {
          debugPrint('Failed to update consultation messages: $e');
        }
      }
    }

    if (senderRole != 'user') {
      final preview = text.trim().length > 80
          ? '${text.trim().substring(0, 80)}...'
          : text.trim();
      unawaited(
        NotificationService().createNotification(
          userId: thread.userId,
          title: 'Balasan Baru dari $senderName',
          body: preview,
          type: NotificationTypes.chat,
          referenceId: thread.id,
        ),
      );
    }
  }

  Future<void> toggleThreadResolved(String threadId, bool resolved) async {
    final idx = _threads.indexWhere((t) => t.id == threadId);
    if (idx == -1) return;
    _threads[idx].isResolved = resolved;
    _recordThreadOverride(_threads[idx]);
    final version = _threadOverrideVersions[threadId];
    notifyListeners();

    final chatRef = _consultationsRef;
    if (chatRef != null) {
      try {
        await chatRef.doc(threadId).set(
          {'isResolved': resolved},
          SetOptions(merge: true),
        );
        if (_threadOverrideVersions[threadId] == version) {
          _localThreadOverrides.remove(threadId);
        }
      } catch (e) {
        debugPrint('Failed to update thread resolved state: $e');
      }
    }
  }
}
