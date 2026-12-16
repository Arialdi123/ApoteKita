import 'package:flutter/material.dart';
import '../splash_screen.dart';

/// Splash animasi yang tampil saat AuthGate menunggu stream Firebase.
class SplashScreenWrapper extends StatelessWidget {
  const SplashScreenWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return const SplashScreen(navigateWhenComplete: false);
  }
}
