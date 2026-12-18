import 'package:flutter/material.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../models/notification.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/notification_service.dart';
import '../user/consultation_tab.dart';

/// Halaman daftar notifikasi in-app.
/// Tap item untuk menandai dibaca dan membuka layar terkait.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  IconData _iconForType(String type) {
    switch (type) {
      case NotificationTypes.order:
        return AppIcons.local_shipping_rounded;
      case NotificationTypes.prescription:
        return AppIcons.description_rounded;
      case NotificationTypes.chat:
        return AppIcons.chat_bubble_rounded;
      case NotificationTypes.lowStock:
        return AppIcons.warning_amber_rounded;
      case NotificationTypes.reminder:
        return AppIcons.alarm_rounded;
      default:
        return AppIcons.notifications_rounded;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case NotificationTypes.order:
        return AppColors.green;
      case NotificationTypes.prescription:
        return AppColors.cyan;
      case NotificationTypes.chat:
        return AppColors.cyan;
      case NotificationTypes.lowStock:
        return AppColors.error;
      case NotificationTypes.reminder:
        return AppColors.cyan;
      default:
        return AppColors.green;
    }
  }

  String _formatRelativeOrDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $hh:$mm';
  }

  Future<void> _handleTapNotification(
    BuildContext context,
    AppNotification notif,
  ) async {
    await NotificationService().markAsRead(notif.id);
    if (!context.mounted) return;

    final role = AuthService().currentUser?.role ?? UserRole.user;

    switch (notif.type) {
      case NotificationTypes.order:
        if (notif.referenceId != null && notif.referenceId!.isNotEmpty) {
          Navigator.of(
            context,
          ).pushNamed(AppRoutes.orderDetail, arguments: notif.referenceId);
        } else {
          Navigator.of(context).pushNamed(AppRoutes.orders);
        }
        break;

      case NotificationTypes.chat:
        if (notif.referenceId != null && notif.referenceId!.isNotEmpty) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ConsultationChatScreen(
                threadId: notif.referenceId!,
                senderRole: role == UserRole.apoteker ? 'apoteker' : 'user',
              ),
            ),
          );
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const UserConsultationTab(initialTabIndex: 0),
            ),
          );
        }
        break;

      case NotificationTypes.prescription:
        if (role == UserRole.apoteker || role == UserRole.admin) {
          Navigator.of(context).popUntil((r) => r.isFirst);
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const UserConsultationTab(initialTabIndex: 1),
            ),
          );
        }
        break;

      case NotificationTypes.lowStock:
        if (role == UserRole.apoteker ||
            role == UserRole.pegawai ||
            role == UserRole.admin) {
          Navigator.of(context).popUntil((r) => r.isFirst);
        } else if (notif.referenceId != null && notif.referenceId!.isNotEmpty) {
          Navigator.of(
            context,
          ).pushNamed(AppRoutes.medicineDetail, arguments: notif.referenceId);
        } else {
          Navigator.of(context).pushNamed(AppRoutes.catalog);
        }
        break;

      case NotificationTypes.reminder:
        Navigator.of(context).pushNamed(AppRoutes.medicationReminder);
        break;

      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = NotificationService();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Notifikasi',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          ListenableBuilder(
            listenable: service,
            builder: (context, _) {
              if (service.unreadCount == 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () => service.markAllAsRead(),
                child: const Text(
                  'Tandai Dibaca',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.green,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: service,
        builder: (context, _) {
          final items = service.notifications;
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.green.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        AppIcons.notifications_none_rounded,
                        size: 56,
                        color: AppColors.green,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Belum ada notifikasi',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Pembaruan pesanan, resep, chat, dan stok obat akan muncul di sini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final notif = items[index];
              final color = _colorForType(notif.type);

              return InkWell(
                onTap: () => _handleTapNotification(context, notif),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: notif.isRead
                        ? AppColors.surface
                        : color.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: notif.isRead
                          ? AppColors.border
                          : color.withValues(alpha: 0.45),
                      width: notif.isRead ? 1 : 1.3,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _iconForType(notif.type),
                          color: color,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    notif.title,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: notif.isRead
                                          ? FontWeight.w600
                                          : FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (!notif.isRead)
                                  Container(
                                    width: 9,
                                    height: 9,
                                    margin: const EdgeInsets.only(left: 6),
                                    decoration: BoxDecoration(
                                      color: color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              notif.body,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _formatRelativeOrDate(notif.createdAt),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textHint,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
