import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../app/theme.dart';

// ─── Logo ApoteKita (reusable) ────────────────────────────────────────────────
/// Widget logo ApoteKita yang konsisten dengan Splash Screen.
/// [size] mengontrol tinggi huruf K, [showText] menampilkan teks di bawah logo.
class ApoteKitaLogo extends StatelessWidget {
  final double size;
  final bool showText;

  const ApoteKitaLogo({super.key, this.size = 80, this.showText = true});

  @override
  Widget build(BuildContext context) {
    final logoHeight = size;
    final logoWidth = size * (210 / 150); // Pertahankan rasio dari splash

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: logoWidth,
          height: logoHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // K di kanan
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: SvgPicture.asset(
                  'assets/logo/K.svg',
                  height: logoHeight,
                  fit: BoxFit.contain,
                ),
              ),
              // Plus di tengah (sedikit ke kiri seperti di splash)
              Positioned.fill(
                child: Center(
                  child: Transform.translate(
                    offset: Offset(-(logoWidth * 0.07), 0),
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
        ),
        if (showText) ...[
          const SizedBox(height: 10),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'Apote',
                  style: TextStyle(
                    fontSize: size * 0.28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandGreen,
                    letterSpacing: 0.5,
                  ),
                ),
                TextSpan(
                  text: 'Kita',
                  style: TextStyle(
                    fontSize: size * 0.28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.cyan,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ─── Tactile 3D Button (Duolingo-style) ───────────────────────────────────────
/// Tombol 3D tactile bergaya Duolingo dengan bibir bawah lebih gelap
/// yang turun membal saat ditekan.
class Tactile3DButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final double? height;
  final double? width;
  final Color backgroundColor;
  final Color lipColor;
  final Color? borderColor;
  final double borderWidth;
  final double borderRadius;
  final double lipDepth;

  const Tactile3DButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.height = 54,
    this.width = double.infinity,
    this.backgroundColor = AppColors.brandGreen,
    this.lipColor = const Color(0xFF4EB810),
    this.borderColor,
    this.borderWidth = 1.4,
    this.borderRadius = 14,
    this.lipDepth = 4.0,
  });

  @override
  State<Tactile3DButton> createState() => _Tactile3DButtonState();
}

class _Tactile3DButtonState extends State<Tactile3DButton> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value) return;
    setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final radius = BorderRadius.circular(widget.borderRadius);

    final buttonBox = SizedBox(
      width: widget.width,
      height: widget.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: enabled ? widget.lipColor : AppColors.border,
          borderRadius: radius,
        ),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 65),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.only(
            top: _isPressed ? widget.lipDepth : 0,
            bottom: _isPressed ? 0 : widget.lipDepth,
          ),
          child: Material(
            color: enabled ? widget.backgroundColor : AppColors.disabled,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: widget.borderColor != null
                  ? BorderSide(
                      color: enabled ? widget.borderColor! : AppColors.border,
                      width: widget.borderWidth,
                    )
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: Center(child: widget.child),
          ),
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      onTap: widget.onPressed,
      child: widget.width == null ? IntrinsicWidth(child: buttonBox) : buttonBox,
    );
  }
}

// ─── Gradient Button ─────────────────────────────────────────────────────────
/// Tombol aksi utama ApoteKita bergaya 3D tactile.
class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double? height;

  const GradientButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    return Tactile3DButton(
      height: height,
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppColors.textPrimary,
                ),
              ),
            )
          : Text(
              label,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
    );
  }
}

// ─── Custom Text Field ────────────────────────────────────────────────────────
/// TextField yang konsisten dengan design system ApoteKita.
class AppTextField extends StatelessWidget {
  final String label;
  final String? hint;
  final TextEditingController? controller;
  final bool obscureText;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final TextInputAction? textInputAction;
  final void Function(String)? onFieldSubmitted;
  final FocusNode? focusNode;

  const AppTextField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.validator,
    this.suffixIcon,
    this.prefixIcon,
    this.textInputAction,
    this.onFieldSubmitted,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          validator: validator,
          textInputAction: textInputAction,
          onFieldSubmitted: onFieldSubmitted,
          focusNode: focusNode,
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: suffixIcon,
            prefixIcon: prefixIcon,
          ),
        ),
      ],
    );
  }
}

// ─── Custom Curved Footer Bar (Shared All Roles) ──────────────────────────────
class CurvedFooterItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const CurvedFooterItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

class CurvedFooterBar extends StatelessWidget {
  final int selectedIndex;
  final List<CurvedFooterItem> items;
  final ValueChanged<int> onTap;

  const CurvedFooterBar({
    super.key,
    required this.selectedIndex,
    required this.items,
    required this.onTap,
  });

  static const Color _barColor = AppColors.brandGreen;
  static const Color _cradleColor = AppColors.cyan;
  static const double _barHeight = 64.0;
  static const double _topProtrusion = 14.0;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Container(
      color: AppColors.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: _barHeight + _topProtrusion,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalWidth = constraints.maxWidth;
                final itemWidth = totalWidth / items.length;
                final cradleWidth = (itemWidth * 0.96).clamp(66.0, 90.0);

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // ── Bar dasar mengikuti warna hijau logo ───────────────
                    Positioned(
                      left: 0,
                      right: 0,
                      top: _topProtrusion,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: _barColor,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 12,
                              offset: const Offset(0, -3),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── Aksen biru & indikator aktif yang meluncur halus ───
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: selectedIndex.toDouble()),
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      builder: (context, animIndex, _) {
                        final centerX = (animIndex + 0.5) * itemWidth;
                        final left = centerX - (cradleWidth / 2);

                        return Positioned(
                          left: left,
                          top: 0,
                          width: cradleWidth,
                          height: _barHeight + _topProtrusion - 6,
                          child: CustomPaint(
                            painter: _FooterCradlePainter(color: _cradleColor),
                            child: Align(
                              alignment: const Alignment(0, -0.15),
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: const BoxDecoration(
                                  color: _barColor,
                                  shape: BoxShape.circle,
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  switchInCurve: Curves.easeOutBack,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder: (child, animation) =>
                                      ScaleTransition(
                                        scale: animation,
                                        child: FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        ),
                                      ),
                                  child: Icon(
                                    items[selectedIndex].activeIcon,
                                    key: ValueKey(
                                      items[selectedIndex].activeIcon,
                                    ),
                                    color: AppColors.textPrimary,
                                    size: AppIconSizes.navigation,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    // ── Item-item ikon di atas bar ──────────────────────────
                    Positioned(
                      left: 0,
                      right: 0,
                      top: _topProtrusion,
                      bottom: 0,
                      child: Row(
                        children: List.generate(items.length, (i) {
                          final isSelected = i == selectedIndex;
                          return Expanded(
                            child: Semantics(
                              label: items[i].label,
                              selected: isSelected,
                              button: true,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  splashColor: AppColors.cyan.withValues(
                                    alpha: 0.24,
                                  ),
                                  highlightColor: AppColors.cyan.withValues(
                                    alpha: 0.12,
                                  ),
                                  onTap: () => onTap(i),
                                  child: SizedBox(
                                    height: _barHeight,
                                    child: Center(
                                      child: AnimatedScale(
                                        scale: isSelected ? 0.82 : 1,
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        child: AnimatedOpacity(
                                          opacity: isSelected ? 0.0 : 1.0,
                                          duration: const Duration(
                                            milliseconds: 180,
                                          ),
                                          child: Icon(
                                            items[i].icon,
                                            color: AppColors.textPrimary
                                                .withValues(alpha: 0.72),
                                            size: AppIconSizes.navigation,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // ── Safe area bawah (untuk gesture bar / navigation bar HP) ─────
          if (bottomPad > 0) Container(height: bottomPad, color: _barColor),
        ],
      ),
    );
  }
}

class _FooterCradlePainter extends CustomPainter {
  final Color color;

  const _FooterCradlePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final path = Path()
      ..moveTo(w * 0.04, h * 0.16)
      ..quadraticBezierTo(w * 0.5, -h * 0.04, w * 0.96, h * 0.16)
      ..cubicTo(w * 0.90, h * 0.28, w * 0.80, h * 0.96, w * 0.50, h * 0.96)
      ..cubicTo(w * 0.20, h * 0.96, w * 0.10, h * 0.28, w * 0.04, h * 0.16)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FooterCradlePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
