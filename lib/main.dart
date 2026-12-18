import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'app/theme.dart';
import 'app/routes.dart';
import 'app/auth_gate.dart';

// Phase 1 — Authentication
import 'screens/auth/app_intro_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/change_password_screen.dart';

// Phase 1 — Home & Multi-Role Dashboards
import 'screens/user/home_screen.dart';
import 'screens/apoteker/apoteker_dashboard_screen.dart';
import 'screens/pegawai/pegawai_dashboard_screen.dart';
import 'screens/admin/admin_dashboard_screen.dart';

// Phase 2 — Katalog & Informasi Obat
import 'screens/user/catalog_screen.dart';
import 'screens/user/medicine_detail_screen.dart';
import 'screens/user/drug_interaction_screen.dart';
import 'screens/user/education_screen.dart';
import 'screens/user/article_detail_screen.dart';
import 'screens/user/medication_reminder_screen.dart';

// Phase 3 — Pembelian & Pesanan
import 'screens/user/cart_screen.dart';
import 'screens/user/checkout_screen.dart';
import 'screens/user/order_success_screen.dart';
import 'screens/user/orders_screen.dart';
import 'screens/user/order_detail_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'services/article_service.dart';
import 'services/auth_service.dart';
import 'services/consultation_service.dart';
import 'services/interaction_service.dart';
import 'services/local_notification_service.dart';
import 'services/medicine_service.dart';
import 'services/notification_service.dart';
import 'services/order_service.dart';
import 'services/reminder_service.dart';
import 'models/notification.dart';
import 'widgets/reminder_alarm_dialog.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Kunci orientasi ke portrait only (khusus mobile Android/iOS)
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    // Status bar transparan agar splash native menyatu
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ));
  }

  try {
    if (kIsWeb) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.web,
      ).timeout(const Duration(seconds: 3));
    } else {
      await Firebase.initializeApp();
    }
    // Otomatis isi & sinkronkan koleksi Firestore
    MedicineService().seedIfEmpty();
    ArticleService().seedIfEmpty();
    InteractionService().seedIfEmpty();
    AuthService().syncUsersFromFirestore();
    OrderService().seedIfEmpty();
    ConsultationService().seedIfEmpty();
  } catch (e) {
    debugPrint('Firebase init notice: $e');
  }

  runApp(const ApoteKitaApp());
}

class ApoteKitaApp extends StatefulWidget {
  const ApoteKitaApp({super.key});

  @override
  State<ApoteKitaApp> createState() => _ApoteKitaAppState();
}

class _ApoteKitaAppState extends State<ApoteKitaApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LocalNotificationService().ensureInitialized(
      onTapPayload: _handleNotificationTap,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LocalNotificationService().requestPermissions();
    });

    ReminderService().attachAlertHandler((reminder) {
      final navContext = _navigatorKey.currentContext;
      if (navContext == null) return;
      ReminderAlarmDialog.show(
        navContext,
        reminder: reminder,
        onSnooze5Minutes: () =>
            ReminderService().snoozeReminder(reminder, minutes: 5),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ReminderService().setForegroundState(state == AppLifecycleState.resumed);
  }

  void _handleNotificationTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type'] as String?;
      final referenceId = decoded['referenceId'] as String?;
      final notifId = decoded['notifId'] as String?;

      if (notifId != null && notifId.isNotEmpty) {
        NotificationService().markAsRead(notifId);
      }

      switch (type) {
        case NotificationTypes.reminder:
          navigator.pushNamed(AppRoutes.medicationReminder);
          break;
        case NotificationTypes.order:
          if (referenceId != null && referenceId.isNotEmpty) {
            navigator.pushNamed(AppRoutes.orderDetail, arguments: referenceId);
          } else {
            navigator.pushNamed(AppRoutes.orders);
          }
          break;
        default:
          navigator.pushNamed(AppRoutes.notifications);
          break;
      }
    } catch (e) {
      debugPrint('Notification tap payload notice: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ReminderService().attachAlertHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'ApoteKita',
      theme: AppTheme.light,
      // ── AuthGate sebagai home: menangani semua redirect auth secara reaktif
      home: const AuthGate(),
      routes: {
        // Auth
        AppRoutes.intro: (_) => const AppIntroScreen(),
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.register: (_) => const RegisterScreen(),
        AppRoutes.forgotPassword: (_) => const ForgotPasswordScreen(),
        AppRoutes.changePassword: (_) => const ChangePasswordScreen(),
        AppRoutes.home: (_) => const HomeScreen(),
        AppRoutes.apotekerDashboard: (_) => const ApotekerDashboardScreen(),
        AppRoutes.pegawaiDashboard: (_) => const PegawaiDashboardScreen(),
        AppRoutes.adminDashboard: (_) => const AdminDashboardScreen(),

        // Phase 2 — tanpa arguments
        AppRoutes.drugInteraction: (_) => const DrugInteractionScreen(),
        AppRoutes.education: (_) => const EducationScreen(),
        AppRoutes.medicationReminder: (_) => const MedicationReminderScreen(),

        // Phase 3 — tanpa arguments
        AppRoutes.cart: (_) => const CartScreen(),
        AppRoutes.checkout: (_) => const CheckoutScreen(),
        AppRoutes.orders: (_) => const OrdersScreen(),
        AppRoutes.notifications: (_) => const NotificationsScreen(),
      },
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case AppRoutes.catalog:
            final category = settings.arguments as String?;
            return MaterialPageRoute(
              builder: (_) => CatalogScreen(initialCategory: category),
              settings: settings,
            );

          case AppRoutes.medicineDetail:
            return MaterialPageRoute(
              builder: (_) => const MedicineDetailScreen(),
              settings: settings,
            );

          case AppRoutes.articleDetail:
            return MaterialPageRoute(
              builder: (_) => const ArticleDetailScreen(),
              settings: settings,
            );

          case AppRoutes.orderSuccess:
            return MaterialPageRoute(
              builder: (_) => const OrderSuccessScreen(),
              settings: settings,
            );

          case AppRoutes.orderDetail:
            return MaterialPageRoute(
              builder: (_) => const OrderDetailScreen(),
              settings: settings,
            );

          default:
            return null;
        }
      },
    );
  }
}
