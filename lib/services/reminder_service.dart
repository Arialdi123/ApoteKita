import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/medication_reminder.dart';
import '../models/notification.dart';
import 'local_notification_service.dart';
import 'notification_service.dart';

/// Service pengelola Pengingat Jadwal Minum Obat.
/// Sinkron secara real-time dengan Cloud Firestore (`medication_reminders`),
/// mendukung fallback offline in-memory, serta pemantau jadwal berjalan in-app.
class ReminderService extends ChangeNotifier {
  static final ReminderService _instance = ReminderService._internal();
  factory ReminderService() => _instance;
  ReminderService._internal();

  final List<MedicationReminder> _reminders = [];
  final List<MedicationReminder> _offlineReminders = [];
  final Map<String, String> _lastFiredMinuteKey = {};
  final Map<String, String> _snoozedTimeById = {};

  String? _activeUserId;
  int _sessionEpoch = 0;
  bool _isForeground = true;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  Timer? _schedulerTimer;
  void Function(MedicationReminder reminder)? _onReminderTriggered;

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

  /// Pasang handler alarm UI (dipanggil di `main.dart`).
  void attachAlertHandler(
    void Function(MedicationReminder reminder)? handler,
  ) {
    _onReminderTriggered = handler;
    if (handler == null) {
      _stopScheduler();
    } else if (_activeUserId != null && _isForeground) {
      _startScheduler();
    }
  }

  /// Hemat baterai: jeda timer polling saat aplikasi di latar belakang (karena
  /// AlarmManager OS sudah menangani jadwal via `LocalNotificationService`).
  void setForegroundState(bool isForeground) {
    if (_isForeground == isForeground) return;
    _isForeground = isForeground;
    if (isForeground) {
      if (_onReminderTriggered != null && _activeUserId != null) {
        _startScheduler();
        checkDueReminders();
      }
    } else {
      _stopScheduler();
    }
  }

  void _startScheduler() {
    if (_onReminderTriggered == null ||
        _activeUserId == null ||
        !_isForeground) {
      return;
    }
    _schedulerTimer?.cancel();
    _schedulerTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => checkDueReminders(),
    );
  }

  void _stopScheduler() {
    _schedulerTimer?.cancel();
    _schedulerTimer = null;
  }

  String _formatMinute(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _formatDateMinuteKey(DateTime dt) {
    final y = dt.year.toString();
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d ${_formatMinute(dt)}';
  }

  /// Cek apakah ada pengingat aktif yang waktunya cocok dengan jam sekarang (`HH:mm`).
  void checkDueReminders({DateTime? now}) {
    if (_activeUserId == null || _onReminderTriggered == null) return;
    final current = now ?? DateTime.now();
    final currentHHmm = _formatMinute(current);
    final minuteKey = _formatDateMinuteKey(current);

    for (final item in activeReminders) {
      final snoozeTarget = _snoozedTimeById[item.id];
      final targetHHmm = snoozeTarget ?? item.timeOfDay;
      if (targetHHmm != currentHHmm) continue;
      if (_lastFiredMinuteKey[item.id] == minuteKey) continue;

      _lastFiredMinuteKey[item.id] = minuteKey;
      if (snoozeTarget != null) {
        _snoozedTimeById.remove(item.id);
      }
      _triggerReminder(item);
    }
  }

  /// Picu notifikasi in-app + pop-up sistem + alarm suara untuk pengingat tertentu.
  void triggerNow(MedicationReminder item) {
    unawaited(LocalNotificationService().showMedicationReminderPopup(item));
    _triggerReminder(item);
  }

  /// Tunda pengingat sementara selama [minutes] menit (baik in-app maupun OS).
  void snoozeReminder(MedicationReminder item, {int minutes = 5}) {
    final target = DateTime.now().add(Duration(minutes: minutes));
    _snoozedTimeById[item.id] = _formatMinute(target);
    _lastFiredMinuteKey.remove(item.id);
    unawaited(
      LocalNotificationService().scheduleSnoozeReminder(item, minutes: minutes),
    );
  }

  void _triggerReminder(MedicationReminder item) {
    final uid = _activeUserId;
    if (uid != null && uid.isNotEmpty) {
      unawaited(
        NotificationService().createNotification(
          userId: uid,
          title: 'Waktunya Minum ${item.medicineName}',
          body:
              '${item.dosage} (${item.frequency}) • Jadwal ${item.timeOfDay} WIB',
          type: NotificationTypes.reminder,
          referenceId: item.id,
        ),
      );
    }
    _onReminderTriggered?.call(item);
  }

  Future<void> setUserSession(String? userId) async {
    final epoch = ++_sessionEpoch;
    final oldSub = _sub;
    _sub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }

    _reminders.clear();
    _snoozedTimeById.clear();
    if (userId == null || userId.isEmpty) {
      _activeUserId = null;
      _stopScheduler();
      unawaited(
        LocalNotificationService().syncMedicationReminders(
          const [],
          isLoggedIn: false,
        ),
      );
      notifyListeners();
      return;
    }

    _activeUserId = userId;
    if (_isForeground) {
      _startScheduler();
    }

    final ref = _ref;
    if (ref == null) {
      _reminders
          .addAll(_offlineReminders.where((r) => r.userId == userId));
      _sortReminders();
      unawaited(
        LocalNotificationService().syncMedicationReminders(
          _reminders,
          isLoggedIn: true,
        ),
      );
      notifyListeners();
      return;
    }

    _reminders.addAll(_offlineReminders.where((r) => r.userId == userId));
    _sortReminders();
    unawaited(
      LocalNotificationService().syncMedicationReminders(
        _reminders,
        isLoggedIn: true,
      ),
    );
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
        unawaited(
          LocalNotificationService().syncMedicationReminders(
            _reminders,
            isLoggedIn: true,
          ),
        );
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
    unawaited(
      LocalNotificationService().syncMedicationReminders(
        _reminders,
        isLoggedIn: _activeUserId != null,
      ),
    );
    notifyListeners();
    checkDueReminders();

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
    _lastFiredMinuteKey.remove(updated.id);
    _snoozedTimeById.remove(updated.id);
    _sortReminders();
    unawaited(
      LocalNotificationService().syncMedicationReminders(
        _reminders,
        isLoggedIn: _activeUserId != null,
      ),
    );
    notifyListeners();
    checkDueReminders();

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
    _lastFiredMinuteKey.remove(id);
    _snoozedTimeById.remove(id);
    unawaited(LocalNotificationService().cancelMedicationReminder(id));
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
    _stopScheduler();
    final oldSub = _sub;
    _sub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    super.dispose();
  }
}
