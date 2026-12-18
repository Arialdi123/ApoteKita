import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_widgets.dart';

/// Halaman onboarding modern ApoteKita (3 slide geser) sebelum Login.
/// Mempertahankan palet warna `AppColors` dengan visual lega, animasi halus,
/// tombol Lewati, indikator slide, serta CTA bertahap (`Lanjut` → `Mulai Sekarang`).
class AppIntroScreen extends StatefulWidget {
  final VoidCallback? onContinue;

  const AppIntroScreen({super.key, this.onContinue});

  @override
  State<AppIntroScreen> createState() => _AppIntroScreenState();
}

class _IntroSlideData {
  final String eyebrow;
  final String title;
  final String subtitle;
  final Color accent;
  final Color secondaryAccent;
  final bool useBrandLogo;
  final IconData? heroIcon;

  const _IntroSlideData({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.secondaryAccent,
    this.useBrandLogo = false,
    this.heroIcon,
  });
}

class _AppIntroScreenState extends State<AppIntroScreen>
    with SingleTickerProviderStateMixin {
  static const List<_IntroSlideData> _slides = [
    _IntroSlideData(
      eyebrow: 'APOTEK DIGITAL',
      title: 'Selamat Datang di ApoteKita',
      subtitle:
          'Cari informasi obat terpercaya, konsultasi dengan apoteker, dan pesan obat secara aman dalam satu aplikasi.',
      accent: AppColors.cyan,
      secondaryAccent: AppColors.brandGreen,
      useBrandLogo: true,
    ),
    _IntroSlideData(
      eyebrow: 'KONSULTASI & RESEP',
      title: 'Cek Obat & Konsultasi Apoteker',
      subtitle:
          'Deteksi potensi interaksi serta alergi obat otomatis, atau unggah foto resep dokter untuk divalidasi apoteker.',
      accent: AppColors.brandGreen,
      secondaryAccent: AppColors.cyan,
      heroIcon: AppIcons.medical_information_rounded,
    ),
    _IntroSlideData(
      eyebrow: 'ORDER & PENGINGAT',
      title: 'Checkout Mudah & Pengingat Obat',
      subtitle:
          'Stok real-time, pilih antar atau ambil di apotek, atur jadwal minum obat, dan unduh struk PDF kapan saja.',
      accent: AppColors.orange,
      secondaryAccent: AppColors.brandGreen,
      heroIcon: AppIcons.local_shipping_rounded,
    ),
  ];

  late final PageController _pageController;
  late final AnimationController _entranceController;
  late final Animation<double> _fadeAnim;
  int _currentPage = 0;

  bool get _isLastPage => _currentPage == _slides.length - 1;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _fadeAnim = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _entranceController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _completeIntro() {
    if (widget.onContinue != null) {
      widget.onContinue!();
      return;
    }

    AuthService().completeIntro();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    }
  }

  void _handlePrimaryAction() {
    if (_isLastPage) {
      _completeIntro();
      return;
    }

    _pageController.nextPage(
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeSlide = _slides[_currentPage];

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Latar ambient lembut yang berubah mengikuti slide aktif ───────
          Positioned(
            top: -120,
            right: -100,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    activeSlide.accent.withValues(alpha: 0.14),
                    activeSlide.accent.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -130,
            left: -100,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    activeSlide.secondaryAccent.withValues(alpha: 0.12),
                    activeSlide.secondaryAccent.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),

          // ── Konten Utama ───────────────────────────────────────────────────
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: Column(
                    children: [
                      _buildTopBar(),
                      Expanded(
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: _slides.length,
                          onPageChanged: (index) {
                            setState(() => _currentPage = index);
                          },
                          itemBuilder: (context, index) {
                            return _IntroSlidePage(
                              data: _slides[index],
                              isActive: index == _currentPage,
                            );
                          },
                        ),
                      ),
                      _buildBottomControls(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
      child: Row(
        children: [
          const ApoteKitaLogo(size: 24, showText: false),
          const SizedBox(width: 8),
          const Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Apote',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandGreen,
                    letterSpacing: -0.3,
                  ),
                ),
                TextSpan(
                  text: 'Kita',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.cyan,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: _isLastPage ? 0.0 : 1.0,
            child: IgnorePointer(
              ignoring: _isLastPage,
              child: TextButton(
                key: const Key('intro_skip_button'),
                onPressed: _completeIntro,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Lewati'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Indikator slide modern (expanding pill dot)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_slides.length, (index) {
              final isActive = index == _currentPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: isActive ? 26 : 7,
                height: 7,
                decoration: BoxDecoration(
                  gradient: isActive ? AppColors.brandGradient : null,
                  color: isActive ? null : AppColors.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            }),
          ),
          const SizedBox(height: 22),

          // Tombol aksi utama 3D tactile ala Duolingo
          Tactile3DButton(
            key: const Key('intro_continue_button'),
            height: 56,
            borderRadius: 16,
            lipDepth: 4.5,
            onPressed: _handlePrimaryAction,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isLastPage ? 'Mulai Sekarang' : 'Lanjut',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  AppIcons.arrow_forward_rounded,
                  size: 19,
                  color: AppColors.textPrimary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroSlidePage extends StatelessWidget {
  final _IntroSlideData data;
  final bool isActive;

  const _IntroSlidePage({
    required this.data,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Visual Hero Stage ──────────────────────────────────────────
            AnimatedScale(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              scale: isActive ? 1.0 : 0.94,
              child: _SlideHeroVisual(data: data),
            ),
            const SizedBox(height: 28),

            // ── Eyebrow Chip ───────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: data.accent.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                data.eyebrow,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: data.accent == AppColors.brandGreen
                      ? AppColors.cyan
                      : data.accent,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // ── Judul ──────────────────────────────────────────────────────
            Text(
              data.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                height: 1.2,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),

            // ── Deskripsi Singkat ──────────────────────────────────────────
            Text(
              data.subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideHeroVisual extends StatelessWidget {
  final _IntroSlideData data;

  const _SlideHeroVisual({required this.data});

  @override
  Widget build(BuildContext context) {
    final badgeIconColor = data.accent == AppColors.brandGreen
        ? AppColors.cyan
        : data.accent;

    return SizedBox(
      width: double.infinity,
      height: 190,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Aura radial lembut tanpa garis/kotak pembungkus
          Container(
            width: 168,
            height: 168,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  data.accent.withValues(alpha: 0.16),
                  data.accent.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),

          // Logo / ikon utama langsung tampil terbuka tanpa box
          data.useBrandLogo
              ? const ApoteKitaLogo(size: 86, showText: false)
              : Icon(
                  data.heroIcon,
                  size: 76,
                  color: badgeIconColor,
                ),
        ],
      ),
    );
  }
}
