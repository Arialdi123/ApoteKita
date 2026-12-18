import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../models/medication_reminder.dart';
import '../../services/auth_service.dart';
import '../../services/local_notification_service.dart';
import '../../services/reminder_service.dart';

class MedicationReminderScreen extends StatefulWidget {
  const MedicationReminderScreen({super.key});

  @override
  State<MedicationReminderScreen> createState() =>
      _MedicationReminderScreenState();
}

class _MedicationReminderScreenState extends State<MedicationReminderScreen> {
  final ReminderService _reminderService = ReminderService();
  final AuthService _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    final isGuest = _authService.isGuestMode || !_authService.isLoggedIn;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Pengingat Jadwal Minum Obat'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      floatingActionButton: isGuest
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openReminderForm(),
              backgroundColor: AppColors.cyan,
              foregroundColor: Colors.white,
              icon: const Icon(AppIcons.add_alarm_rounded),
              label: const Text('Tambah Jadwal'),
            ),
      body: isGuest
          ? _buildEmptyView(
              icon: AppIcons.alarm_rounded,
              title: 'Masuk untuk Mengatur Pengingat',
              subtitle:
                  'Login terlebih dahulu agar jadwal minum obat tersimpan ke akun Anda.',
              actionLabel: 'Masuk / Daftar',
              onAction: () => _authService.exitGuestMode(),
            )
          : ListenableBuilder(
              listenable: _reminderService,
              builder: (context, _) {
                final list = _reminderService.reminders;
                if (list.isEmpty) {
                  return _buildEmptyView(
                    icon: AppIcons.alarm_add_rounded,
                    title: 'Belum Ada Jadwal Minum Obat',
                    subtitle:
                        'Tambahkan pengingat agar tidak terlewat mengonsumsi obat sesuai dosis.',
                    actionLabel: 'Buat Pengingat',
                    onAction: () => _openReminderForm(),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = list[index];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: item.isActive
                              ? AppColors.cyan.withValues(alpha: 0.35)
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: item.isActive
                                  ? AppColors.cyan.withValues(alpha: 0.12)
                                  : AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  AppIcons.alarm_rounded,
                                  size: 18,
                                  color: item.isActive
                                      ? AppColors.cyan
                                      : AppColors.textSecondary,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.timeOfDay,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: item.isActive
                                        ? AppColors.cyan
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.medicineName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: item.isActive
                                        ? AppColors.textPrimary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.dosage} • ${item.frequency}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                if (item.notes.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    item.notes,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: () async {
                                    await LocalNotificationService()
                                        .requestPermissions();
                                    _reminderService.triggerNow(item);
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.green.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          AppIcons.notifications_rounded,
                                          size: 13,
                                          color: AppColors.green,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Tes Alarm',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.green,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            children: [
                              Switch.adaptive(
                                value: item.isActive,
                                activeTrackColor: AppColors.cyan,
                                onChanged: (val) => _reminderService
                                    .toggleReminder(item.id, val),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      AppIcons.edit_outlined,
                                      size: 19,
                                      color: AppColors.cyan,
                                    ),
                                    tooltip: 'Ubah',
                                    onPressed: () =>
                                        _openReminderForm(existing: item),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      AppIcons.delete_outline_rounded,
                                      size: 19,
                                      color: AppColors.error,
                                    ),
                                    tooltip: 'Hapus',
                                    onPressed: () => _confirmDelete(item),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildEmptyView({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.cyan),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.cyan,
                foregroundColor: Colors.white,
              ),
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openReminderForm({MedicationReminder? existing}) async {
    final formKey = GlobalKey<FormState>();
    final medCtrl = TextEditingController(text: existing?.medicineName ?? '');
    final dosageCtrl = TextEditingController(text: existing?.dosage ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String selectedFreq = existing?.frequency ?? 'Setiap Hari';
    TimeOfDay selectedTime = const TimeOfDay(hour: 8, minute: 0);

    if (existing != null && existing.timeOfDay.contains(':')) {
      final parts = existing.timeOfDay.split(':');
      final h = int.tryParse(parts[0]) ?? 8;
      final m = int.tryParse(parts[1]) ?? 0;
      selectedTime = TimeOfDay(hour: h, minute: m);
    }

    const frequencies = [
      'Setiap Hari',
      '1x Sehari',
      '2x Sehari',
      '3x Sehari',
      'Sesudah Makan',
      'Sebelum Makan',
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final timeStr =
              '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}';

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null
                          ? 'Tambah Pengingat Obat'
                          : 'Ubah Pengingat Obat',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: medCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Obat',
                        hintText: 'Contoh: Paracetamol 500mg',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Nama obat wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: dosageCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Dosis / Takaran',
                        hintText: 'Contoh: 1 Tablet',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Dosis wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: ctx,
                          initialTime: selectedTime,
                        );
                        if (picked != null) {
                          setModalState(() => selectedTime = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Jam Pengingat',
                          suffixIcon: Icon(AppIcons.access_time_rounded),
                        ),
                        child: Text(
                          '$timeStr WIB',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: frequencies.contains(selectedFreq)
                          ? selectedFreq
                          : frequencies.first,
                      decoration: const InputDecoration(
                        labelText: 'Frekuensi / Aturan',
                      ),
                      items: frequencies
                          .map(
                            (f) => DropdownMenuItem(value: f, child: Text(f)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => selectedFreq = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Catatan Tambahan (Opsional)',
                        hintText: 'Contoh: Minum dengan air putih',
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        await LocalNotificationService().requestPermissions(
                          requestExactAlarm: true,
                        );
                        if (existing == null) {
                          await _reminderService.addReminder(
                            medicineName: medCtrl.text,
                            dosage: dosageCtrl.text,
                            timeOfDay: timeStr,
                            frequency: selectedFreq,
                            notes: notesCtrl.text,
                          );
                        } else {
                          await _reminderService.updateReminder(
                            existing.copyWith(
                              medicineName: medCtrl.text.trim(),
                              dosage: dosageCtrl.text.trim(),
                              timeOfDay: timeStr,
                              frequency: selectedFreq,
                              notes: notesCtrl.text.trim(),
                            ),
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cyan,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        existing == null ? 'Simpan Jadwal' : 'Perbarui Jadwal',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(MedicationReminder item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Pengingat?'),
        content: Text(
          'Hapus jadwal minum "${item.medicineName}" pukul ${item.timeOfDay}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _reminderService.deleteReminder(item.id);
    }
  }
}
