import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import '../models/user.dart';
import '../services/auth_service.dart';
import '../screens/auth/app_intro_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/user/home_screen.dart';
import '../screens/apoteker/apoteker_dashboard_screen.dart';
import '../screens/pegawai/pegawai_dashboard_screen.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import 'splash_screen_wrapper.dart';

/// AuthGate memantau status autentikasi & mengarahkan pengguna
/// ke dashboard yang sesuai dengan role-nya (Pengguna, Apoteker, Pegawai, Admin).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  static Widget widgetForRole(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return const AdminDashboardScreen();
      case UserRole.apoteker:
        return const ApotekerDashboardScreen();
      case UserRole.pegawai:
        return const PegawaiDashboardScreen();
      case UserRole.user:
        return const HomeScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final bool firebaseAvailable = _isFirebaseAvailable();

    return ListenableBuilder(
      listenable: authService,
      builder: (context, _) {
        // Jika sedang proses logout, langsung tampilkan LoginScreen
        if (authService.isLoggingOut) {
          return const LoginScreen();
        }

        // Jika sesi sudah aktif di AuthService (akun 4 role / Firebase tersinkron)
        if (authService.isLoggedIn && authService.currentUser != null) {
          return widgetForRole(authService.currentUser!.role);
        }

        // Mode tamu: izinkan akses beranda & katalog tanpa login
        if (authService.isGuestMode) {
          return const HomeScreen();
        }

        if (firebaseAvailable) {
          return StreamBuilder<fb_auth.User?>(
            stream: fb_auth.FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SplashScreenWrapper();
              }

              final fbUser = snapshot.data;
              final activeFbUser = fb_auth.FirebaseAuth.instance.currentUser;
              if (!authService.isLoggingOut &&
                  !authService.isRegistering &&
                  fbUser != null &&
                  activeFbUser != null &&
                  fbUser.uid == activeFbUser.uid) {
                if (!authService.isLoggedIn) {
                  authService.syncFromFirebaseUser(fbUser);
                }
                final role = authService.currentUser?.role ?? UserRole.user;
                return widgetForRole(role);
              }

              if (authService.isLoggedIn && authService.currentUser != null) {
                return widgetForRole(authService.currentUser!.role);
              }

              if (!authService.hasCompletedIntro) {
                return const AppIntroScreen();
              }

              return const LoginScreen();
            },
          );
        }

        if (!authService.hasCompletedIntro) {
          return const AppIntroScreen();
        }

        return const LoginScreen();
      },
    );
  }

  bool _isFirebaseAvailable() {
    try {
      fb_auth.FirebaseAuth.instance;
      return true;
    } catch (_) {
      return false;
    }
  }
}
