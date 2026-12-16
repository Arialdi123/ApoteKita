import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'app/routes.dart';
import 'app/theme.dart';

/// Splash screen modern ApoteKita dengan transisi mulus dari native splash
/// putih (`flutter_native_splash`), soft ambient glow, logo squircle elevated,
/// tipografi modern, serta indikator loading gradasi minimal.
class SplashScreen extends StatefulWidget {
  final bool navigateWhenComplete;

  const SplashScreen({super.key, this.navigateWhenComplete = true});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _ambientController;

  // ─── Animasi Entrance (terkoordinasi, total 950 ms) ────────────────────────
  late final Animation<double> _cardFade;
  late final Animation<double> _cardScale;
  late final Animation<double> _markNudge;
  late final Animation<double> _textFade;
  late final Animation<double> _textSlide;
  late final Animation<double> _footerFade;

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat();

    _cardFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );

    _cardScale = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.58, curve: Curves.easeOutBack),
      ),
    );

    // Geser mikro elegan agar simbol Plus & K tetap terasa hidup tanpa berlebihan
    _markNudge = Tween<double>(begin: 8.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.05, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _textFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.28, 0.78, curve: Curves.easeOut),
    );

    _textSlide = Tween<double>(begin: 16.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.28, 0.78, curve: Curves.easeOutCubic),
      ),
    );

    _footerFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.48, 1.0, curve: Curves.easeOut),
    );

    _runAnimationSequence();
  }

  Future<void> _runAnimationSequence() async {
    try {
      await _entranceController.forward();
      if (!mounted) return;

      await Future.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;

      if (widget.navigateWhenComplete) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      }
    } on TickerCanceled {
      // Splash dapat langsung digantikan begitu status autentikasi Firebase siap.
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Latar ambient halus (selaras dengan native splash putih) ──────
          const _AmbientBackground(),

          // ── Konten Utama ───────────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _entranceController,
                  _ambientController,
                ]),
                builder: (context, _) {
                  final pulseT = _ambientController.value;
                  final ringScale = 0.94 + (0.34 * Curves.easeOut.transform(pulseT));
                  final ringOpacity =
                      ((1.0 - pulseT) * 0.24 * _cardFade.value).clamp(0.0, 1.0);

                  return Column(
                    children: [
                      const Spacer(flex: 5),

                      // ── Hero Logo Mark dalam Squircle Card ─────────────────
                      Opacity(
                        opacity: _cardFade.value.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: _cardScale.value,
                          child: SizedBox(
                            width: 172,
                            height: 172,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Lingkaran halo statis super tipis
                                Container(
                                  width: 154,
                                  height: 154,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.brandGreen.withValues(
                                        alpha: 0.14,
                                      ),
                                      width: 1.2,
                                    ),
                                  ),
                                ),

                                // Cincin ripple halus saat memuat
                                Transform.scale(
                                  scale: ringScale,
                                  child: Container(
                                    width: 126,
                                    height: 126,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(36),
                                      border: Border.all(
                                        color: AppColors.cyan.withValues(
                                          alpha: ringOpacity,
                                        ),
                                        width: 1.8,
                                      ),
                                    ),
                                  ),
                                ),

                                // Container utama logo (elevated squircle)
                                Container(
                                  width: 124,
                                  height: 124,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(34),
                                    border: Border.all(
                                      color: AppColors.border.withValues(
                                        alpha: 0.75,
                                      ),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.05,
                                        ),
                                        blurRadius: 28,
                                        offset: const Offset(0, 12),
                                      ),
                                      BoxShadow(
                                        color: AppColors.cyan.withValues(
                                          alpha: 0.10,
                                        ),
                                        blurRadius: 24,
                                        offset: const Offset(6, 10),
                                      ),
                                      BoxShadow(
                                        color: AppColors.brandGreen.withValues(
                                          alpha: 0.09,
                                        ),
                                        blurRadius: 20,
                                        offset: const Offset(-6, 6),
                                      ),
                                    ],
                                  ),
                                  child: _AnimatedBrandMark(
                                    nudgeOffset: _markNudge.value,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // ── Wordmark & Tagline ─────────────────────────────────
                      Opacity(
                        opacity: _textFade.value.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, _textSlide.value),
                          child: Column(
                            children: [
                              const Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'Apote',
                                      style: TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.brandGreen,
                                        letterSpacing: -0.6,
                                        height: 1.1,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'Kita',
                                      style: TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.cyan,
                                        letterSpacing: -0.6,
                                        height: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Apotek & layanan kesehatan dalam genggaman',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondary,
                                  letterSpacing: -0.1,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const Spacer(flex: 6),

                      // ── Footer: Loading Bar Gradasi & Versi ────────────────
                      Opacity(
                        opacity: _footerFade.value.clamp(0.0, 1.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _GradientLoadingBar(progress: pulseT),
                            const SizedBox(height: 14),
                            const Text(
                              'ApoteKita  •  v1.0.0',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textHint,
                                letterSpacing: 0.25,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 28),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft ambient orbs using strictly brand palette colors with very low opacity.
class _AmbientBackground extends StatelessWidget {
  const _AmbientBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Top-right soft cyan glow
        Positioned(
          top: -110,
          right: -90,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.cyan.withValues(alpha: 0.13),
                  AppColors.cyan.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
        // Bottom-left soft brand green glow
        Positioned(
          bottom: -120,
          left: -100,
          child: Container(
            width: 320,
            height: 320,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.brandGreen.withValues(alpha: 0.13),
                  AppColors.brandGreen.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Logo interlocking K + Plus mempertahankan rasio resmi `ApoteKitaLogo`.
class _AnimatedBrandMark extends StatelessWidget {
  final double nudgeOffset;

  const _AnimatedBrandMark({required this.nudgeOffset});

  @override
  Widget build(BuildContext context) {
    const double logoHeight = 66;
    const double logoWidth = logoHeight * (210 / 150);

    return SizedBox(
      width: logoWidth,
      height: logoHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Transform.translate(
              offset: Offset(nudgeOffset, 0),
              child: SvgPicture.asset(
                'assets/logo/K.svg',
                height: logoHeight,
                fit: BoxFit.contain,
              ),
            ),
          ),
          Positioned.fill(
            child: Center(
              child: Transform.translate(
                offset: Offset(-(logoWidth * 0.07) - nudgeOffset, 0),
                child: SvgPicture.asset(
                  'assets/logo/Plus.svg',
                  width: logoHeight * 0.83,
                  height: logoHeight * 0.83,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Indikator loading pill tipis dengan animasi geser halus memakai brandGradient.
class _GradientLoadingBar extends StatelessWidget {
  final double progress;

  const _GradientLoadingBar({required this.progress});

  static const double _trackWidth = 116;
  static const double _barWidth = 44;

  @override
  Widget build(BuildContext context) {
    final eased = Curves.easeInOutCubic.transform(progress);
    final dx = -_barWidth + ((_trackWidth + _barWidth) * eased);

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: _trackWidth,
        height: 4,
        color: AppColors.surfaceVariant,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Transform.translate(
            offset: Offset(dx, 0),
            child: Container(
              width: _barWidth,
              height: 4,
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
