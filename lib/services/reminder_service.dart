import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/medication_reminder.dart';

/// Service pengelola Pengingat Jadwal Minum Obat.
/// Sinkron secara real-time dengan Cloud Firestore (`medication_reminders`)
/// dan mendukung fallback offline in-memory.
class ReminderService extends ChangeNotifier {
  static final ReminderService _instance = ReminderService._internal();
  factory ReminderService() => _instance;
  ReminderService._internal();

  final List<MedicationReminder> _reminders = [];
  final List<MedicationReminder> _offlineReminders = [];
  String? _activeUserId;
  int _sessionEpoch = 0;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _ref {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('medication_reminders');
    } catch (_) {
      return null;
    }
  }

  List<MedicationReminder> get reminders => List.unmodifiable(_reminders);

  List<MedicationReminder> get activeReminders =>
      _reminders.where((r) => r.isActive).toList(growable: false);

  Future<void> setUserSession(String? userId) async {
    final epoch = ++_sessionEpoch;
    final oldSub = _sub;
    _sub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }

    _reminders.clear();
    if (userId == null || userId.isEmpty) {
      _activeUserId = null;
      notifyListeners();
      return;
    }

    _activeUserId = userId;
    final ref = _ref;
    if (ref == null) {
      _reminders
          .addAll(_offlineReminders.where((r) => r.userId == userId));
      _sortReminders();
      notifyListeners();
      return;
    }

    _reminders.addAll(_offlineReminders.where((r) => r.userId == userId));
    _sortReminders();
    notifyListeners();

    _sub = ref.where('userId', isEqualTo: userId).snapshots().listen(
      (snap) {
        if (epoch != _sessionEpoch) return;
        final loaded = snap.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return MedicationReminder.fromMap(data);
        }).toList();
        _reminders
          ..clear()
          ..addAll(loaded);
        _sortReminders();
        notifyListeners();
      },
      onError: (e) {
        debugPrint('ReminderService stream notice: $e');
      },
    );
  }

  void _sortReminders() {
    _reminders.sort((a, b) => a.timeOfDay.compareTo(b.timeOfDay));
  }

  Future<MedicationReminder> addReminder({
    required String medicineName,
    required String dosage,
    required String timeOfDay,
    String frequency = 'Setiap Hari',
    String notes = '',
  }) async {
    final uid = _activeUserId ?? 'guest_01';
    final now = DateTime.now();
    final id = 'REM-${now.millisecondsSinceEpoch}';
    final reminder = MedicationReminder(
      id: id,
      userId: uid,
      medicineName: medicineName.trim(),
      dosage: dosage.trim(),
      timeOfDay: timeOfDay,
      frequency: frequency.trim().isEmpty ? 'Setiap Hari' : frequency.trim(),
      notes: notes.trim(),
      isActive: true,
      createdAt: now,
    );

    _offlineReminders.removeWhere((r) => r.id == id);
    _offlineReminders.add(reminder);
    _reminders.removeWhere((r) => r.id == id);
    _reminders.add(reminder);
    _sortReminders();
    notifyListeners();

    final ref = _ref;
    if (ref != null && _activeUserId != null) {
      try {
        await ref.doc(id).set(reminder.toMap());
      } catch (e) {
        debugPrint('ReminderService addReminder Firestore notice: $e');
      }
    }
    return reminder;
  }

  Future<void> updateReminder(MedicationReminder updated) async {
    final offIdx = _offlineReminders.indexWhere((r) => r.id == updated.id);
    if (offIdx != -1) {
      _offlineReminders[offIdx] = updated;
    }
    final idx = _reminders.indexWhere((r) => r.id == updated.id);
    if (idx != -1) {
      _reminders[idx] = updated;
    }
    _sortReminders();
    notifyListeners();

    final ref = _ref;
    if (ref != null && _activeUserId != null) {
      try {
        await ref.doc(updated.id).set(updated.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('ReminderService updateReminder Firestore notice: $e');
      }
    }
  }

  Future<void> toggleReminder(String id, bool isActive) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    await updateReminder(_reminders[idx].copyWith(isActive: isActive));
  }

  Future<void> deleteReminder(String id) async {
    _offlineReminders.removeWhere((r) => r.id == id);
    _reminders.removeWhere((r) => r.id == id);
    notifyListeners();

    final ref = _ref;
    if (ref != null && _activeUserId != null) {
      try {
        await ref.doc(id).delete();
      } catch (e) {
        debugPrint('ReminderService deleteReminder Firestore notice: $e');
      }
    }
  }

  @override
  void dispose() {
    final oldSub = _sub;
    _sub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    super.dispose();
  }
}
