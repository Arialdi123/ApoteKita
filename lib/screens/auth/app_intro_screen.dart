import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_widgets.dart';

/// Halaman pengenalan aplikasi sebelum masuk ke halaman Login.
/// Menampilkan sapaan maskot/logo dengan speech bubble bergaya ramah,
/// deskripsi fungsi utama, serta cara kerja aplikasi ApoteKita.
class AppIntroScreen extends StatefulWidget {
  final VoidCallback? onContinue;

  const AppIntroScreen({super.key, this.onContinue});

  @override
  State<AppIntroScreen> createState() => _AppIntroScreenState();
}

class _AppIntroScreenState extends State<AppIntroScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _popAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _popAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutBack,
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _handleContinue() {
    if (widget.onContinue != null) {
      widget.onContinue!();
      return;
    }

    AuthService().completeIntro();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                // ── Top Badge ──────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.cyan.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.local_pharmacy_rounded,
                              size: 15,
                              color: AppColors.cyan,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Pengenalan Aplikasi',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.cyan,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Konten Scrollable ──────────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ── Hero Speech Bubble + Maskot Logo ─────────────
                          ScaleTransition(
                            scale: _popAnim,
                            child: _buildMascotHeader(),
                          ),

                          const SizedBox(height: 20),

                          // ── Deskripsi & Fungsi Aplikasi ──────────────────
                          _buildDescriptionCard(),

                          const SizedBox(height: 14),

                          // ── Cara Kerja Aplikasi ──────────────────────────
                          _buildHowItWorksCard(),
                        ],
                      ),
                    ),
                  ),
                ),

                // ── Tombol LANJUTKAN Pinned di Bawah ───────────────────────
                _buildBottomContinueBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMascotHeader() {
    return Column(
      children: [
        // Speech bubble ala Duolingo dengan penunjuk ke bawah
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border, width: 1.5),
                boxShadow: AppShadows.card,
              ),
              child: const Column(
                children: [
                  Text(
                    'Hai! Aku ApoteKita!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Asisten apotek digital untuk kesehatanmu',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            CustomPaint(
              size: const Size(18, 10),
              painter: _BubbleTailPainter(
                fillColor: AppColors.surface,
                borderColor: AppColors.border,
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        // Maskot/Logo dengan bayangan oval lembut di bawah
        Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Container(
              width: 94,
              height: 18,
              margin: const EdgeInsets.only(bottom: 2),
              decoration: BoxDecoration(
                color: AppColors.cyan.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: ApoteKitaLogo(size: 72, showText: false),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDescriptionCard() {
    const features = [
      (
        icon: AppIcons.medical_information_rounded,
        color: AppColors.cyan,
        title: 'Katalog Obat, Cek Interaksi & Alergi',
        desc:
            'Cari obat sesuai keluhan, cek potensi interaksi antar obat, dan dapatkan peringatan alergi otomatis.',
      ),
      (
        icon: AppIcons.chat_bubble_rounded,
        color: AppColors.green,
        title: 'Konsultasi & Tebus Resep Apoteker',
        desc:
            'Chat real-time dengan apoteker serta unggah foto resep dokter untuk divalidasi dengan aman.',
      ),
      (
        icon: AppIcons.receipt_long_rounded,
        color: AppColors.orange,
        title: 'Pesan Obat, Pengingat & Struk PDF',
        desc:
            'Checkout stok real-time, atur pengingat jadwal minum obat, dan unduh struk transaksi kapan saja.',
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Apa itu ApoteKita?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'ApoteKita adalah aplikasi apotek digital yang memudahkan Anda mencari informasi obat terpercaya, berkonsultasi dengan apoteker, hingga memesan obat secara aman dalam satu aplikasi.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          ...features.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: item.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.icon, size: 18, color: item.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.desc,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHowItWorksCard() {
    const steps = [
      (
        step: '1',
        title: 'Masuk Akun atau Mode Tamu',
        desc:
            'Login memakai Email, Google, atau Nomor HP, lalu lengkapi data alergi obat di profil Anda.',
      ),
      (
        step: '2',
        title: 'Pilih Obat atau Unggah Resep',
        desc:
            'Telusuri katalog, cek keamanan interaksi & alergi, atau ajukan foto resep ke apoteker.',
      ),
      (
        step: '3',
        title: 'Checkout & Pantau Real-Time',
        desc:
            'Pilih ambil di apotek atau antar ke alamat, bayar, pantau status pesanan, dan unduh struk PDF.',
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                AppIcons.lightbulb_outline_rounded,
                size: 18,
                color: AppColors.cyan,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cara Kerja Aplikasi',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(steps.length, (index) {
            final item = steps[index];
            final isLast = index == steps.length - 1;
            return Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      item.step,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.desc,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildBottomContinueBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF52BA14),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Material(
              color: AppColors.brandGreen,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('intro_continue_button'),
                onTap: _handleContinue,
                child: const Center(
                  child: Text(
                    'LANJUTKAN',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;

  const _BubbleTailPainter({
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fillPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();

    final borderPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0);

    canvas.drawPath(
      fillPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      borderPath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}
