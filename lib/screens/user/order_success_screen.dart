import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../config/midtrans_config.dart';
import '../../models/order.dart';
import '../../services/order_service.dart';
import '../../widgets/order_widgets.dart';

/// Halaman Pesanan Berhasil Dibuat
class OrderSuccessScreen extends StatefulWidget {
  final String? orderId;

  const OrderSuccessScreen({super.key, this.orderId});

  @override
  State<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends State<OrderSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _successController;
  late final Animation<double> _ringScale;
  late final Animation<double> _iconScale;
  late final Animation<double> _checkProgress;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _successController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _ringScale = Tween<double>(begin: 0.65, end: 1).animate(
      CurvedAnimation(
        parent: _successController,
        curve: const Interval(0, 0.78, curve: Curves.easeOutBack),
      ),
    );
    _iconScale = Tween<double>(begin: 0.25, end: 1).animate(
      CurvedAnimation(
        parent: _successController,
        curve: const Interval(0.18, 0.72, curve: Curves.easeOutBack),
      ),
    );
    _checkProgress = CurvedAnimation(
      parent: _successController,
      curve: const Interval(0.48, 0.88, curve: Curves.easeOutCubic),
    );
    _fade = CurvedAnimation(
      parent: _successController,
      curve: const Interval(0.08, 0.72, curve: Curves.easeOut),
    );
    _successController.forward();
  }

  @override
  void dispose() {
    _successController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final resolvedOrderId = widget.orderId ?? (args is String ? args : null);
    final order = resolvedOrderId == null
        ? null
        : OrderService().getOrderById(resolvedOrderId);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(
            context,
          ).pushNamedAndRemoveUntil(AppRoutes.splash, (route) => false);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                const Spacer(),
                _buildAnimatedSuccessMark(),
                const SizedBox(height: 26),
                FadeTransition(
                  opacity: _fade,
                  child: Column(
                    children: [
                      const Text(
                        'Pesanan Berhasil Dibuat!',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        order?.paymentStatus == PaymentStatus.paid
                            ? 'Pembayaran Anda berhasil. Pesanan sedang diproses oleh apoteker kami.'
                            : (MidtransConfig.isConfigured &&
                                    order != null &&
                                    order.paymentMethod !=
                                        PaymentMethod.payAtPharmacy)
                                ? 'Pesanan berhasil dibuat. Silakan lanjutkan pembayaran melalui Midtrans Sandbox.'
                                : 'Pesanan tercatat dan sedang diproses. Status pembayaran akan diperbarui setelah verifikasi.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                if (order != null)
                  FadeTransition(
                    opacity: _fade,
                    child: _buildOrderSummary(order),
                  ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      final navigator = Navigator.of(context);
                      navigator.pushNamedAndRemoveUntil(
                        AppRoutes.splash,
                        (route) => false,
                      );
                      if (order != null) {
                        navigator.pushNamed(
                          AppRoutes.orderDetail,
                          arguments: order.id,
                        );
                      }
                    },
                    child: Text(
                      (MidtransConfig.isConfigured &&
                              order != null &&
                              order.paymentMethod !=
                                  PaymentMethod.payAtPharmacy &&
                              order.paymentStatus == PaymentStatus.pending)
                          ? 'Bayar Sekarang via Midtrans'
                          : 'Lihat Detail Pesanan',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        AppRoutes.splash,
                        (route) => false,
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text(
                      'Kembali ke Beranda',
                      style: TextStyle(color: AppColors.textPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedSuccessMark() {
    return SizedBox(
      width: 132,
      height: 132,
      child: AnimatedBuilder(
        animation: _successController,
        builder: (context, _) => Transform.scale(
          scale: _ringScale.value,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.green.withValues(alpha: 0.08),
              border: Border.all(
                color: AppColors.green.withValues(alpha: 0.18),
                width: 2,
              ),
            ),
            child: Center(
              child: Transform.scale(
                scale: _iconScale.value,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.successGradient,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.brandGreenShadow,
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: CustomPaint(
                    painter: _SuccessCheckPainter(_checkProgress.value),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrderSummary(Order order) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          _buildInfoRow('Nomor Pesanan', order.id, isHighlight: true),
          const Divider(height: 20),
          _buildInfoRow('Jumlah Item', '${order.totalItemCount} item'),
          const SizedBox(height: 10),
          _buildInfoRow('Metode Pembayaran', order.paymentMethod.label),
          const SizedBox(height: 10),
          _buildInfoRow(
            'Status Pembayaran',
            order.paymentStatus.label,
            color: order.paymentStatus.color,
          ),
          const SizedBox(height: 10),
          _buildInfoRow(
            'Status Pesanan',
            order.orderStatus.label,
            color: order.orderStatus.color,
          ),
          const Divider(height: 20),
          _buildInfoRow('Total', formatRupiah(order.total), isTotal: true),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value, {
    bool isHighlight = false,
    bool isTotal = false,
    Color? color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 14 : 12,
              color: isTotal ? AppColors.textPrimary : AppColors.textSecondary,
              fontWeight: isTotal ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isTotal ? 16 : 12,
              fontWeight: (isHighlight || isTotal)
                  ? FontWeight.w800
                  : FontWeight.w600,
              color:
                  color ?? (isTotal ? AppColors.green : AppColors.textPrimary),
            ),
          ),
        ),
      ],
    );
  }
}

class _SuccessCheckPainter extends CustomPainter {
  final double progress;

  const _SuccessCheckPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.27, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.68)
      ..lineTo(size.width * 0.75, size.height * 0.35);
    final metric = path.computeMetrics().first;
    final visiblePath = metric.extractPath(0, metric.length * progress);
    final paint = Paint()
      ..color = AppColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(visiblePath, paint);
  }

  @override
  bool shouldRepaint(covariant _SuccessCheckPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
