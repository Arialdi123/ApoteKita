import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../app/theme.dart';
import '../models/medication_reminder.dart';
import '../models/notification.dart';

/// Layanan notifikasi lokal sistem OS (Android/iOS heads-up pop-up & alarm terjadwal).
/// Hemat baterai: pengingat jadwal obat diserahkan ke AlarmManager OS via `zonedSchedule`,
/// tanpa layanan background polling yang menguras baterai.
class LocalNotificationService {
  static final LocalNotificationService _instance =
      LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  static const String _updatesChannelId = 'apotekita_updates_v2';
  static const String _updatesChannelName = 'Notifikasi Pesanan & Resep';
  static const String _updatesChannelDesc =
      'Pemberitahuan real-time status pesanan, validasi resep, chat apoteker, dan stok obat.';

  static const String _remindersChannelId = 'apotekita_reminders_v2';
  static const String _remindersChannelName = 'Alarm Pengingat Minum Obat';
  static const String _remindersChannelDesc =
      'Alarm pop-up pengingat jadwal minum obat sesuai waktu yang ditentukan.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _timeZoneInitialized = false;
  bool _unavailable = false;
  bool _permissionRequested = false;

  void Function(String? payload)? _onTapPayload;
  final Map<String, String> _scheduledSignatures = {};

  bool get _isRunningInTest {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return false;
    }
  }

  bool get _isSupportedPlatform {
    if (kIsWeb || _isRunningInTest || _unavailable) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  void _ensureTimeZoneInitialized() {
    if (_timeZoneInitialized) return;
    _timeZoneInitialized = true;
    try {
      tz_data.initializeTimeZones();
      final offset = DateTime.now().timeZoneOffset;
      tz.Location? matched;

      // Prioritaskan zona waktu Indonesia agar cepat tanpa iterasi panjang.
      const preferred = [
        'Asia/Jakarta',
        'Asia/Makassar',
        'Asia/Jayapura',
      ];
      for (final name in preferred) {
        try {
          final loc = tz.getLocation(name);
          if (loc.currentTimeZone.offset == offset) {
            matched = loc;
            break;
          }
        } catch (_) {}
      }

      if (matched == null) {
        for (final loc in tz.timeZoneDatabase.locations.values) {
          if (loc.currentTimeZone.offset == offset) {
            matched = loc;
            break;
          }
        }
      }

      matched ??= tz.Location(
        'DeviceLocal',
        [tz.minTime],
        [0],
        [
          tz.TimeZone(
            offset,
            isDst: false,
            abbreviation: DateTime.now().timeZoneName,
          ),
        ],
      );
      tz.setLocalLocation(matched);
    } catch (e) {
      debugPrint('Timezone init notice: $e');
    }
  }

  /// Inisialisasi plugin notifikasi lokal & daftarkan handler ketukan notifikasi.
  Future<void> ensureInitialized({
    void Function(String? payload)? onTapPayload,
  }) async {
    if (onTapPayload != null) {
      _onTapPayload = onTapPayload;
    }
    if (_initialized || !_isSupportedPlatform) return;

    _ensureTimeZoneInitialized();

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
      );

      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (details) {
          _onTapPayload?.call(details.payload);
        },
      );

      _initialized = true;

      // Cek apakah aplikasi dibuka langsung dari ketukan pop-up notifikasi.
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails != null &&
          launchDetails.didNotificationLaunchApp &&
          launchDetails.notificationResponse?.payload != null) {
        final payload = launchDetails.notificationResponse!.payload;
        Future.microtask(() => _onTapPayload?.call(payload));
      }
    } catch (e) {
      _unavailable = true;
      debugPrint('LocalNotificationService init notice: $e');
    }
  }

  /// Minta izin pop-up notifikasi OS (Android 13+ POST_NOTIFICATIONS)
  /// dan opsional izin alarm presisi saat pengguna menyimpan pengingat obat.
  Future<void> requestPermissions({bool requestExactAlarm = false}) async {
    if (!_isSupportedPlatform) return;
    await ensureInitialized();
    if (!_initialized) return;

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        if (androidImpl != null) {
          if (!_permissionRequested) {
            _permissionRequested = true;
            await androidImpl.requestNotificationsPermission();
          }
          if (requestExactAlarm) {
            final canExact =
                await androidImpl.canScheduleExactNotifications() ?? true;
            if (!canExact) {
              await androidImpl.requestExactAlarmsPermission();
            }
          }
        }
      }
    } catch (e) {
      debugPrint('LocalNotificationService permission notice: $e');
    }
  }

  int _stableId(String raw) {
    var hash = 0x811c9dc5;
    for (final code in raw.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  String _summaryForType(String type) {
    switch (type) {
      case NotificationTypes.order:
        return 'Update Pesanan • ApoteKita';
      case NotificationTypes.prescription:
        return 'Validasi Resep • ApoteKita';
      case NotificationTypes.chat:
        return 'Chat Apoteker • ApoteKita';
      case NotificationTypes.lowStock:
        return 'Peringatan Stok • ApoteKita';
      case NotificationTypes.reminder:
        return 'Pengingat Obat • ApoteKita';
      default:
        return 'ApoteKita';
    }
  }

  Color _accentForType(String type) {
    switch (type) {
      case NotificationTypes.lowStock:
        return AppColors.error;
      case NotificationTypes.chat:
      case NotificationTypes.prescription:
      case NotificationTypes.reminder:
        return AppColors.cyan;
      default:
        return AppColors.green;
    }
  }

  AndroidNotificationCategory _categoryForType(String type) {
    switch (type) {
      case NotificationTypes.chat:
        return AndroidNotificationCategory.message;
      case NotificationTypes.reminder:
        return AndroidNotificationCategory.alarm;
      case NotificationTypes.order:
        return AndroidNotificationCategory.status;
      default:
        return AndroidNotificationCategory.recommendation;
    }
  }

  String _encodePayload({
    required String type,
    String? referenceId,
    String? notifId,
  }) {
    return jsonEncode({
      'type': type,
      if (referenceId != null && referenceId.isNotEmpty)
        'referenceId': referenceId,
      if (notifId != null && notifId.isNotEmpty) 'notifId': notifId,
    });
  }

  /// Tampilkan pop-up notifikasi heads-up sistem untuk notifikasi aplikasi
  /// (status pesanan, validasi resep, balasan chat, stok menipis).
  Future<void> showAppNotification(AppNotification notif) async {
    if (!_isSupportedPlatform) return;
    await ensureInitialized();
    if (!_initialized) return;

    final accent = _accentForType(notif.type);
    final summary = _summaryForType(notif.type);

    final androidDetails = AndroidNotificationDetails(
      _updatesChannelId,
      _updatesChannelName,
      channelDescription: _updatesChannelDesc,
      importance: Importance.max,
      priority: Priority.high,
      color: accent,
      playSound: true,
      enableVibration: true,
      ticker: notif.title,
      category: _categoryForType(notif.type),
      styleInformation: BigTextStyleInformation(
        notif.body,
        contentTitle: notif.title,
        summaryText: summary,
      ),
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentSound: true,
      presentBadge: true,
    );

    try {
      await _plugin.show(
        id: _stableId('ntf:${notif.id}'),
        title: notif.title,
        body: notif.body,
        notificationDetails: NotificationDetails(
          android: androidDetails,
          iOS: darwinDetails,
        ),
        payload: _encodePayload(
          type: notif.type,
          referenceId: notif.referenceId,
          notifId: notif.id,
        ),
      );
    } catch (e) {
      debugPrint('LocalNotificationService showAppNotification notice: $e');
    }
  }

  NotificationDetails _buildReminderNotificationDetails(
    MedicationReminder reminder,
  ) {
    final notePart = reminder.notes.trim().isNotEmpty
        ? '\nCatatan: ${reminder.notes.trim()}'
        : '';
    final bigBody =
        'Dosis: ${reminder.dosage} (${reminder.frequency}) • Jadwal ${reminder.timeOfDay} WIB$notePart';

    final androidDetails = AndroidNotificationDetails(
      _remindersChannelId,
      _remindersChannelName,
      channelDescription: _remindersChannelDesc,
      importance: Importance.max,
      priority: Priority.max,
      color: AppColors.cyan,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      ledColor: AppColors.cyan,
      ledOnMs: 800,
      ledOffMs: 600,
      ticker: 'Waktunya minum ${reminder.medicineName}!',
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      styleInformation: BigTextStyleInformation(
        bigBody,
        contentTitle: 'Waktunya Minum ${reminder.medicineName}',
        summaryText: 'Pengingat Obat • ApoteKita',
      ),
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentSound: true,
      presentBadge: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    return NotificationDetails(android: androidDetails, iOS: darwinDetails);
  }

  /// Tampilkan pop-up heads-up pengingat obat secara langsung (misalnya Tes Alarm).
  Future<void> showMedicationReminderPopup(MedicationReminder reminder) async {
    if (!_isSupportedPlatform) return;
    await ensureInitialized();
    if (!_initialized) return;

    try {
      await _plugin.show(
        id: _stableId('rem-now:${reminder.id}'),
        title: 'Waktunya Minum ${reminder.medicineName}',
        body:
            '${reminder.dosage} (${reminder.frequency}) • Jadwal ${reminder.timeOfDay} WIB',
        notificationDetails: _buildReminderNotificationDetails(reminder),
        payload: _encodePayload(
          type: NotificationTypes.reminder,
          referenceId: reminder.id,
        ),
      );
    } catch (e) {
      debugPrint(
        'LocalNotificationService showMedicationReminderPopup notice: $e',
      );
    }
  }

  Future<AndroidScheduleMode> _resolveScheduleMode() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }
    try {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final canExact = await androidImpl?.canScheduleExactNotifications();
      if (canExact == true) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    } catch (_) {}
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  tz.TZDateTime _nextDailyOccurrence(String timeOfDay) {
    final parts = timeOfDay.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 8 : 8;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  String _signatureFor(MedicationReminder r) =>
      '${r.id}|${r.timeOfDay}|${r.medicineName}|${r.dosage}|${r.frequency}|${r.notes}';

  /// Sinkronkan jadwal alarm OS secara efisien: hanya memperbarui alarm yang berubah.
  Future<void> syncMedicationReminders(
    List<MedicationReminder> reminders, {
    required bool isLoggedIn,
  }) async {
    if (!_isSupportedPlatform) return;
    await ensureInitialized();
    if (!_initialized) return;

    if (!isLoggedIn) {
      final idsToCancel = _scheduledSignatures.keys.toList();
      _scheduledSignatures.clear();
      for (final id in idsToCancel) {
        await cancelMedicationReminder(id);
      }
      return;
    }

    final activeById = <String, MedicationReminder>{
      for (final r in reminders)
        if (r.isActive) r.id: r,
    };

    // Batalkan jadwal yang sudah dihapus atau dinonaktifkan.
    final removedIds = _scheduledSignatures.keys
        .where((id) => !activeById.containsKey(id))
        .toList();
    for (final id in removedIds) {
      _scheduledSignatures.remove(id);
      await cancelMedicationReminder(id);
    }

    if (activeById.isEmpty) return;
    final mode = await _resolveScheduleMode();

    for (final entry in activeById.entries) {
      final r = entry.value;
      final sig = _signatureFor(r);
      if (_scheduledSignatures[r.id] == sig) continue;

      try {
        await _plugin.zonedSchedule(
          id: _stableId('rem:${r.id}'),
          title: 'Waktunya Minum ${r.medicineName}',
          body:
              '${r.dosage} (${r.frequency}) • Jadwal ${r.timeOfDay} WIB',
          scheduledDate: _nextDailyOccurrence(r.timeOfDay),
          notificationDetails: _buildReminderNotificationDetails(r),
          androidScheduleMode: mode,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: _encodePayload(
            type: NotificationTypes.reminder,
            referenceId: r.id,
          ),
        );
        _scheduledSignatures[r.id] = sig;
      } catch (e) {
        debugPrint(
          'LocalNotificationService scheduleDaily notice (${r.id}): $e',
        );
      }
    }
  }

  /// Jadwalkan pengingat tunda (snooze) satu kali melalui AlarmManager OS
  /// sehingga tetap berbunyi meski aplikasi ditutup/diminimalkan.
  Future<void> scheduleSnoozeReminder(
    MedicationReminder reminder, {
    int minutes = 5,
  }) async {
    if (!_isSupportedPlatform) return;
    await ensureInitialized();
    if (!_initialized) return;

    try {
      final mode = await _resolveScheduleMode();
      final scheduled = tz.TZDateTime.now(
        tz.local,
      ).add(Duration(minutes: minutes));
      await _plugin.zonedSchedule(
        id: _stableId('snooze:${reminder.id}'),
        title: 'Pengingat Tunda: ${reminder.medicineName}',
        body:
            'Waktunya minum ${reminder.dosage} • Ditunda $minutes menit dari ${reminder.timeOfDay} WIB',
        scheduledDate: scheduled,
        notificationDetails: _buildReminderNotificationDetails(reminder),
        androidScheduleMode: mode,
        payload: _encodePayload(
          type: NotificationTypes.reminder,
          referenceId: reminder.id,
        ),
      );
    } catch (e) {
      debugPrint('LocalNotificationService snooze notice: $e');
    }
  }

  /// Batalkan alarm harian dan alarm tunda untuk suatu pengingat.
  Future<void> cancelMedicationReminder(String reminderId) async {
    _scheduledSignatures.remove(reminderId);
    if (!_isSupportedPlatform || !_initialized) return;
    try {
      await _plugin.cancel(id: _stableId('rem:$reminderId'));
      await _plugin.cancel(id: _stableId('snooze:$reminderId'));
    } catch (e) {
      debugPrint('LocalNotificationService cancel notice: $e');
    }
  }
}
