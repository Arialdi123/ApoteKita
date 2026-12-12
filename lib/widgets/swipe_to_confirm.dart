import 'package:flutter/material.dart';

import '../app/theme.dart';

class SwipeToConfirm extends StatefulWidget {
  final String label;
  final VoidCallback onConfirmed;

  const SwipeToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
  });

  @override
  State<SwipeToConfirm> createState() => _SwipeToConfirmState();
}

class _SwipeToConfirmState extends State<SwipeToConfirm> {
  static const double _height = 58;
  static const double _knobSize = 48;
  static const double _horizontalInset = 5;

  double _progress = 0;
  bool _confirmed = false;

  void _updateProgress(DragUpdateDetails details, double maxDrag) {
    if (_confirmed || maxDrag <= 0) return;
    setState(() {
      _progress = (_progress + details.delta.dx / maxDrag).clamp(0.0, 1.0);
    });
  }

  void _finishSwipe() {
    if (_confirmed) return;
    if (_progress < 0.92) {
      setState(() => _progress = 0);
      return;
    }

    setState(() {
      _progress = 1;
      _confirmed = true;
    });
    widget.onConfirmed();
  }

  void _cancelSwipe() {
    if (_confirmed) return;
    setState(() => _progress = 0);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      hint: 'Geser tombol dari kiri ke kanan hingga penuh untuk melanjutkan',
      button: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxDrag =
              (constraints.maxWidth - (_horizontalInset * 2) - _knobSize).clamp(
                0.0,
                double.infinity,
              );
          final fillWidth = _knobSize + maxDrag * _progress;

          return GestureDetector(
            onHorizontalDragUpdate: (details) =>
                _updateProgress(details, maxDrag),
            onHorizontalDragEnd: (_) => _finishSwipe(),
            onHorizontalDragCancel: _cancelSwipe,
            child: Container(
              height: _height,
              decoration: BoxDecoration(
                color: AppColors.brandGreen.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(_height / 2),
                border: Border.all(
                  color: AppColors.brandGreen.withValues(alpha: 0.35),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_height / 2),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 100),
                      curve: Curves.easeOut,
                      width: fillWidth + (_horizontalInset * 2),
                      height: _height,
                      decoration: const BoxDecoration(
                        gradient: AppColors.brandGradient,
                      ),
                    ),
                    Center(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 120),
                        opacity: _progress > 0.4 ? 0 : 1,
                        child: Text(
                          _confirmed ? 'Memproses...' : widget.label,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: _progress == 0
                          ? const Duration(milliseconds: 220)
                          : Duration.zero,
                      curve: Curves.easeOutCubic,
                      left: _horizontalInset + maxDrag * _progress,
                      top: (_height - _knobSize) / 2,
                      child: Container(
                        width: _knobSize,
                        height: _knobSize,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.textPrimary.withValues(
                                alpha: 0.16,
                              ),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          _confirmed
                              ? AppIcons.check_rounded
                              : AppIcons.chevron_right_rounded,
                          color: AppColors.textPrimary,
                          size: 30,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
