import 'package:flutter/material.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../services/notification_service.dart';

/// Ikon lonceng notifikasi di AppBar dengan badge jumlah belum dibaca real-time.
class NotificationBellIcon extends StatelessWidget {
  final Color iconColor;
  final VoidCallback? onTap;

  const NotificationBellIcon({
    super.key,
    this.iconColor = AppColors.textPrimary,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final service = NotificationService();

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        return StreamBuilder<int>(
          stream: service.unreadCountStream(),
          initialData: service.unreadCount,
          builder: (context, snapshot) {
            final unread = snapshot.data ?? service.unreadCount;

            return Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  tooltip: 'Notifikasi',
                  icon: Icon(
                    Icons.notifications_rounded,
                    color: iconColor,
                    size: 24,
                  ),
                  onPressed: onTap ??
                      () => Navigator.of(context)
                          .pushNamed(AppRoutes.notifications),
                ),
                if (unread > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Center(
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
