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
  final IconData topChipIcon;
  final String topChipLabel;
  final IconData bottomChipIcon;
  final String bottomChipLabel;

  const _IntroSlideData({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.secondaryAccent,
    this.useBrandLogo = false,
    this.heroIcon,
    required this.topChipIcon,
    required this.topChipLabel,
    required this.bottomChipIcon,
    required this.bottomChipLabel,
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
      topChipIcon: AppIcons.verified_rounded,
      topChipLabel: 'Informasi Jelas',
      bottomChipIcon: AppIcons.health_and_safety_rounded,
      bottomChipLabel: 'Cek Aman',
    ),
    _IntroSlideData(
      eyebrow: 'KONSULTASI & RESEP',
      title: 'Cek Obat & Konsultasi Apoteker',
      subtitle:
          'Deteksi potensi interaksi serta alergi obat otomatis, atau unggah foto resep dokter untuk divalidasi apoteker.',
      accent: AppColors.brandGreen,
      secondaryAccent: AppColors.cyan,
      heroIcon: AppIcons.medical_information_rounded,
      topChipIcon: AppIcons.compare_arrows_rounded,
      topChipLabel: 'Cek Interaksi',
      bottomChipIcon: AppIcons.chat_bubble_rounded,
      bottomChipLabel: 'Chat Apoteker',
    ),
    _IntroSlideData(
      eyebrow: 'ORDER & PENGINGAT',
      title: 'Checkout Mudah & Pengingat Obat',
      subtitle:
          'Stok real-time, pilih antar atau ambil di apotek, atur jadwal minum obat, dan unduh struk PDF kapan saja.',
      accent: AppColors.orange,
      secondaryAccent: AppColors.brandGreen,
      heroIcon: AppIcons.local_shipping_rounded,
      topChipIcon: AppIcons.alarm_rounded,
      topChipLabel: 'Pengingat Obat',
      bottomChipIcon: AppIcons.picture_as_pdf_rounded,
      bottomChipLabel: 'Struk PDF',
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

          // Tombol aksi utama flat & modern
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              key: const Key('intro_continue_button'),
              onPressed: _handlePrimaryAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandGreen,
                foregroundColor: AppColors.textPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_isLastPage ? 'Mulai Sekarang' : 'Lanjut'),
                  const SizedBox(width: 8),
                  const Icon(AppIcons.arrow_forward_rounded, size: 19),
                ],
              ),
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

    return Container(
      width: double.infinity,
      height: 228,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: LinearGradient(
          colors: [
            data.accent.withValues(alpha: 0.09),
            data.secondaryAccent.withValues(alpha: 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: data.accent.withValues(alpha: 0.14),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Cincin dekoratif lembut
          Container(
            width: 158,
            height: 158,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.surface.withValues(alpha: 0.75),
                width: 1.6,
              ),
            ),
          ),

          // Medallion utama di tengah
          Container(
            width: 112,
            height: 112,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.65),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: data.accent.withValues(alpha: 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: data.useBrandLogo
                ? const ApoteKitaLogo(size: 58, showText: false)
                : Icon(
                    data.heroIcon,
                    size: 50,
                    color: badgeIconColor,
                  ),
          ),

          // Chip melayang kiri atas
          Positioned(
            top: 18,
            left: 16,
            child: _FloatingFeaturePill(
              icon: data.topChipIcon,
              label: data.topChipLabel,
              color: badgeIconColor,
            ),
          ),

          // Chip melayang kanan bawah
          Positioned(
            bottom: 18,
            right: 16,
            child: _FloatingFeaturePill(
              icon: data.bottomChipIcon,
              label: data.bottomChipLabel,
              color: data.secondaryAccent == AppColors.brandGreen
                  ? AppColors.cyan
                  : data.secondaryAccent,
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingFeaturePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _FloatingFeaturePill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
