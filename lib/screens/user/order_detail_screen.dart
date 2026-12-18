import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/theme.dart';
import '../../config/midtrans_config.dart';
import '../../models/order.dart';
import '../../services/auth_service.dart';
import '../../services/midtrans_service.dart';
import '../../services/order_service.dart';
import '../../utils/prescription_image_helper.dart';
import '../../widgets/order_widgets.dart';
import '../../widgets/prescription_image_preview.dart';

/// Halaman Detail Pesanan & Tracking
class OrderDetailScreen extends StatefulWidget {
  final String? orderId;

  const OrderDetailScreen({super.key, this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  String? _resolvedId;
  bool _isCancelling = false;
  bool _isProcessingPayment = false;
  String? _midtransRedirectUrl;
  Timer? _midtransPollTimer;
  int _pollAttempts = 0;

  @override
  void dispose() {
    _midtransPollTimer?.cancel();
    super.dispose();
  }

  void _startMidtransAutoPolling(String orderId) {
    _midtransPollTimer?.cancel();
    _pollAttempts = 0;
    _midtransPollTimer = Timer.periodic(const Duration(seconds: 4), (timer) async {
      if (!mounted || _pollAttempts >= 45) {
        timer.cancel();
        return;
      }
      _pollAttempts++;
      try {
        final status = await MidtransService().checkTransactionStatus(orderId);
        if (!mounted) return;
        if (status.isPaid) {
          timer.cancel();
          OrderService().updatePaymentStatus(orderId, PaymentStatus.paid);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pembayaran Midtrans berhasil dikonfirmasi (Lunas)!'),
              backgroundColor: AppColors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else if (status.isFailed) {
          timer.cancel();
          OrderService().updatePaymentStatus(orderId, PaymentStatus.failed);
        }
      } catch (_) {
        // Abaikan error sementara saat polling otomatis
      }
    });
  }

  Future<void> _handleMidtransPay(Order order) async {
    if (_isProcessingPayment) return;
    if (_midtransRedirectUrl != null && _midtransRedirectUrl!.isNotEmpty) {
      final opened = MidtransService().openPaymentPage(_midtransRedirectUrl!);
      if (!opened && mounted) {
        _showMidtransLinkDialog(_midtransRedirectUrl!);
      }
      return;
    }
    setState(() => _isProcessingPayment = true);
    try {
      final snap = await MidtransService().createSnapTransaction(
        order: order,
        customer: AuthService().currentUser,
      );
      if (!mounted) return;
      setState(() => _midtransRedirectUrl = snap.redirectUrl);
      _startMidtransAutoPolling(order.id);

      final opened = MidtransService().openPaymentPage(snap.redirectUrl);
      if (!mounted) return;
      if (opened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Halaman Midtrans dibuat. Jika tab terblokir popup, klik "Buka Halaman Midtrans" lagi.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        await _showMidtransLinkDialog(snap.redirectUrl);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghubungkan ke Midtrans: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessingPayment = false);
    }
  }

  Future<void> _showMidtransLinkDialog(String url) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tautan Pembayaran Midtrans'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Salin dan buka tautan berikut di browser untuk menyelesaikan pembayaran:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            SelectableText(
              url,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.cyan,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tautan pembayaran disalin!')),
              );
            },
            child: const Text('Salin Tautan'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleMidtransCheckStatus(Order order) async {
    if (_isProcessingPayment) return;
    setState(() => _isProcessingPayment = true);
    try {
      final status = await MidtransService().checkTransactionStatus(order.id);
      if (!mounted) return;

      if (status.isPaid) {
        OrderService().updatePaymentStatus(order.id, PaymentStatus.paid);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pembayaran Midtrans berhasil dikonfirmasi (Lunas)!'),
            backgroundColor: AppColors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (status.isFailed) {
        OrderService().updatePaymentStatus(order.id, PaymentStatus.failed);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status Midtrans: ${status.transactionStatus}'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Status saat ini: ${status.transactionStatus}. Selesaikan pembayaran terlebih dahulu.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal cek status Midtrans: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessingPayment = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolvedId == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      _resolvedId = widget.orderId ?? (args is String ? args : null);
    }
  }

  void _handlePayTransfer(Order order) {
    OrderService().updatePaymentStatus(order.id, PaymentStatus.paid);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(
              AppIcons.check_circle_rounded,
              color: AppColors.textPrimary,
              size: 20,
            ),
            SizedBox(width: 8),
            Text(
              'Pembayaran transfer berhasil diverifikasi!',
              style: TextStyle(color: AppColors.textPrimary),
            ),
          ],
        ),
        backgroundColor: AppColors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _handlePayEWallet(Order order) {
    OrderService().updatePaymentStatus(order.id, PaymentStatus.paid);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(
              AppIcons.check_circle_rounded,
              color: AppColors.textPrimary,
              size: 20,
            ),
            SizedBox(width: 8),
            Text(
              'Pembayaran E-Wallet berhasil!',
              style: TextStyle(color: AppColors.textPrimary),
            ),
          ],
        ),
        backgroundColor: AppColors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _handleCancelOrder(Order order) {
    if (_isCancelling) return;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan Pesanan?'),
        content: const Text(
          'Pesanan yang dibatalkan akan otomatis mengembalikan stok obat.',
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(
              'Tidak',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              if (!mounted) return;
              setState(() => _isCancelling = true);
              try {
                final ok = await OrderService().cancelOrder(order.id);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? 'Pesanan dibatalkan dan stok obat dikembalikan.'
                          : 'Pesanan tidak dapat dibatalkan.',
                      style: ok
                          ? const TextStyle(color: AppColors.textPrimary)
                          : null,
                    ),
                    backgroundColor: ok ? AppColors.green : AppColors.error,
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Gagal membatalkan pesanan: $e'),
                    backgroundColor: AppColors.error,
                  ),
                );
              } finally {
                if (mounted) {
                  setState(() => _isCancelling = false);
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
  }

  void _handleConfirmReceived(Order order) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Penerimaan'),
        content: const Text(
          'Apakah Anda sudah menerima seluruh obat dalam pesanan ini dengan baik?',
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(
              'Belum',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              OrderService().confirmReceived(order.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Row(
                    children: [
                      Icon(
                        AppIcons.check_circle_rounded,
                        color: AppColors.textPrimary,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Terima kasih! Pesanan telah selesai.',
                        style: TextStyle(color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  backgroundColor: AppColors.green,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandGreen,
              foregroundColor: AppColors.textPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Ya, Pesanan Diterima'),
          ),
        ],
      ),
    );
  }

  void _showReportProblemSheet(Order order) {
    final categories = [
      'Barang tidak sesuai',
      'Barang kurang',
      'Barang rusak',
      'Pesanan belum diterima',
      'Masalah pembayaran',
      'Lainnya',
    ];

    String selectedCategory = categories.first;
    final textController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Laporkan Masalah Pesanan',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pilih kategori masalah dan berikan rincian kendala yang dialami.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Category Dropdown
                  const Text(
                    'Kategori Masalah',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedCategory,
                        isExpanded: true,
                        items: categories.map((cat) {
                          return DropdownMenuItem(
                            value: cat,
                            child: Text(
                              cat,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedCategory = val);
                          }
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Description input
                  const Text(
                    'Deskripsi Masalah',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: textController,
                    maxLines: 3,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Tuliskan rincian masalah yang terjadi...',
                      filled: true,
                      fillColor: AppColors.background,
                      contentPadding: const EdgeInsets.all(12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Button Kirim
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        final desc = textController.text.trim();
                        if (desc.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Silakan masukkan deskripsi masalah.',
                              ),
                              backgroundColor: AppColors.error,
                            ),
                          );
                          return;
                        }

                        OrderService().reportProblem(
                          order.id,
                          category: selectedCategory,
                          description: desc,
                        );

                        Navigator.of(sheetContext).pop();

                        showDialog(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Row(
                              children: [
                                Icon(
                                  AppIcons.check_circle_rounded,
                                  color: AppColors.green,
                                ),
                                SizedBox(width: 8),
                                Text('Laporan Diterima'),
                              ],
                            ),
                            content: const Text(
                              'Laporan berhasil dikirim. Tim ApotekKita akan menindaklanjuti laporan Anda secepatnya.',
                            ),
                            actions: [
                              ElevatedButton(
                                onPressed: () => Navigator.of(c).pop(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brandGreen,
                                  foregroundColor: AppColors.textPrimary,
                                ),
                                child: const Text('Tutup'),
                              ),
                            ],
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandGreen,
                        foregroundColor: AppColors.textPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Kirim Laporan'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderService();

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final order = _resolvedId != null
            ? orderService.getOrderById(_resolvedId!)
            : null;

        if (order == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail Pesanan')),
            body: const Center(child: Text('Pesanan tidak ditemukan.')),
          );
        }

        final isPendingPayment =
            order.paymentStatus == PaymentStatus.pending &&
            order.paymentMethod != PaymentMethod.payAtPharmacy &&
            order.paymentMethod != PaymentMethod.cod;

        final canConfirmReceived =
            (order.orderStatus == OrderStatus.ready ||
            order.orderStatus == OrderStatus.shipping);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: const Text('Detail Pesanan')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header Card (Nomor Pesanan & Status) ────────────────────
                _buildHeaderCard(order),

                const SizedBox(height: 16),

                // ── Report Problem Notice if reported ───────────────────────
                if (order.problemReport != null) ...[
                  _buildProblemReportedNotice(order.problemReport!),
                  const SizedBox(height: 16),
                ],

                // ── Section 1: Timeline Tracking ────────────────────────────
                _buildCard(
                  title: 'Status Pesanan',
                  icon: AppIcons.timeline_rounded,
                  child: OrderStatusTimeline(order: order),
                ),

                const SizedBox(height: 16),

                // ── Section 2: Simulasi Pembayaran (Jika Pending) ────────────
                if (isPendingPayment) ...[
                  _buildPaymentSimulationBox(order),
                  const SizedBox(height: 16),
                ],

                // ── Section 3: Rincian Produk ────────────────────────────────
                _buildCard(
                  title: 'Produk yang Dibeli (${order.totalItemCount})',
                  icon: AppIcons.medication_rounded,
                  child: Column(
                    children: [
                      ...order.items.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Icon(
                                  resolveMedicineIcon(item.imageIcon),
                                  color: AppColors.green,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.medicineName,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${item.quantity} x ${formatRupiah(item.price)} (${item.unit})',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                formatRupiah(item.subtotal),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ── Section 4: Pengambilan & Alamat ─────────────────────────
                _buildCard(
                  title: 'Informasi Pengambilan',
                  icon: order.pickupMethod.icon,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cyan.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              order.pickupMethod.label,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.cyan,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        order.pickupMethod.description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      if (order.pickupMethod == PickupMethod.delivery &&
                          order.deliveryAddress != null) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Alamat Tujuan:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          order.deliveryAddress!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ── Section 5: Rincian Pembayaran ───────────────────────────
                _buildCard(
                  title: 'Rincian Pembayaran',
                  icon: AppIcons.receipt_rounded,
                  child: Column(
                    children: [
                      _buildRow('Metode Pembayaran', order.paymentMethod.label),
                      const SizedBox(height: 8),
                      _buildRow(
                        'Status Pembayaran',
                        order.paymentStatus.label,
                        color: order.paymentStatus.color,
                      ),
                      const Divider(height: 20, color: AppColors.border),
                      _buildRow(
                        'Subtotal Produk',
                        formatRupiah(order.subtotal),
                      ),
                      const SizedBox(height: 8),
                      _buildRow(
                        'Biaya Pengiriman/Ambil',
                        order.shippingCost == 0
                            ? 'Rp0 (Gratis)'
                            : formatRupiah(order.shippingCost),
                      ),
                      const Divider(height: 20, color: AppColors.border),
                      _buildRow(
                        'Total Pembayaran',
                        formatRupiah(order.total),
                        isTotal: true,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ── Unduh / Cetak Struk PDF ─────────────────────────────────
                DownloadReceiptButton(order: order),

                const SizedBox(height: 16),

                // ── Section 6: Batalkan Pesanan / Laporkan Masalah ──────────
                if (order.orderStatus == OrderStatus.pending ||
                    order.orderStatus == OrderStatus.processing) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isCancelling
                          ? null
                          : () => _handleCancelOrder(order),
                      icon: _isCancelling
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              AppIcons.cancel_outlined,
                              size: 18,
                              color: AppColors.error,
                            ),
                      label: Text(
                        _isCancelling ? 'Membatalkan...' : 'Batalkan Pesanan',
                        style: const TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (order.problemReport == null)
                  Center(
                    child: TextButton.icon(
                      onPressed: () => _showReportProblemSheet(order),
                      icon: const Icon(
                        AppIcons.report_problem_outlined,
                        size: 18,
                        color: AppColors.error,
                      ),
                      label: const Text(
                        'Laporkan Masalah Pesanan',
                        style: TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ── Bottom Sticky Bar (Jika can confirm received) ─────────────────
          bottomNavigationBar: canConfirmReceived
              ? Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 16,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: () => _handleConfirmReceived(order),
                        icon: const Icon(AppIcons.check_circle_outline_rounded),
                        label: const Text('Konfirmasi Pesanan Diterima'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandGreen,
                          foregroundColor: AppColors.textPrimary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _buildHeaderCard(Order order) {
    final date = order.createdAt;
    final formattedDate =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  order.id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: order.orderStatus.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: order.orderStatus.color.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    order.orderStatus.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: order.orderStatus.color,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Dibuat pada: $formattedDate',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleUploadPaymentProof(
    Order order, {
    required bool fromCamera,
  }) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      );
      if (picked == null) return;
      final rawBytes = await picked.readAsBytes();
      final processed = PrescriptionImageHelper.processRawBytes(rawBytes);
      if (!mounted) return;

      OrderService().uploadPaymentProof(
        order.id,
        proofBase64: processed.base64Data,
        note: 'Bukti pembayaran diunggah oleh pelanggan',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bukti pembayaran berhasil diunggah. Menunggu konfirmasi apoteker/admin.',
          ),
          backgroundColor: AppColors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memproses gambar: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Widget _buildPaymentSimulationBox(Order order) {
    if (order.paymentMethod != PaymentMethod.payAtPharmacy &&
        order.paymentMethod != PaymentMethod.cod &&
        MidtransConfig.isConfigured) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cyan.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  AppIcons.account_balance_wallet_rounded,
                  color: AppColors.cyan,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    MidtransConfig.isProduction
                        ? 'Pembayaran Online Midtrans'
                        : 'Pembayaran Midtrans Sandbox',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.cyan,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _midtransRedirectUrl == null
                  ? 'Tekan "Bayar via Midtrans" untuk membuka halaman pembayaran resmi (${order.paymentMethod.label}).'
                  : 'Halaman Midtrans sudah dibuat. Setelah menyelesaikan pembayaran, tekan "Cek Status Pembayaran".',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isProcessingPayment
                    ? null
                    : () => _handleMidtransPay(order),
                icon: _isProcessingPayment
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(
                  _midtransRedirectUrl == null
                      ? 'Bayar via Midtrans'
                      : 'Buka Halaman Midtrans',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandGreen,
                  foregroundColor: AppColors.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isProcessingPayment
                    ? null
                    : () => _handleMidtransCheckStatus(order),
                icon: const Icon(AppIcons.refresh_rounded, size: 18),
                label: const Text('Cek Status Pembayaran'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.cyan,
                  side: const BorderSide(color: AppColors.cyan),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (order.paymentMethod == PaymentMethod.bankTransfer) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.amber.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.amber.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(AppIcons.info_outline, color: AppColors.warning, size: 18),
                SizedBox(width: 8),
                Text(
                  'Instruksi Pembayaran (Simulasi)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orange,
                  ),
                ),
              ],
            ),
            Divider(height: 16, color: AppColors.amber.withValues(alpha: 0.5)),
            const Text(
              'Bank: BCA',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'No. Rekening: 1234567890',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                IconButton(
                  icon: const Icon(AppIcons.copy_rounded, size: 16),
                  onPressed: () {
                    Clipboard.setData(const ClipboardData(text: '1234567890'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Nomor rekening disalin!'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
              ],
            ),
            const Text(
              'Atas Nama: ApotekKita',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            if (order.paymentProofBase64 != null &&
                order.paymentProofBase64!.isNotEmpty) ...[
              const Text(
                'Bukti Pembayaran Terunggah:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              PrescriptionImagePreview(
                imageBase64: order.paymentProofBase64,
                height: 140,
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _handleUploadPaymentProof(order, fromCamera: false),
                    icon: const Icon(AppIcons.photo_library_outlined, size: 16),
                    label: const Text('Unggah Bukti'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _handlePayTransfer(order),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandGreen,
                      foregroundColor: AppColors.textPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Simulasi Lunas'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else if (order.paymentMethod == PaymentMethod.payNow ||
        order.paymentMethod == PaymentMethod.eWallet ||
        order.paymentMethod == PaymentMethod.qris ||
        order.paymentMethod == PaymentMethod.dana) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.green.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  AppIcons.qr_code_2_rounded,
                  color: AppColors.green,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Pembayaran ${order.paymentMethod.label}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Unggah bukti pembayaran atau gunakan simulasi bayar instan.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            if (order.paymentProofBase64 != null &&
                order.paymentProofBase64!.isNotEmpty) ...[
              const SizedBox(height: 10),
              PrescriptionImagePreview(
                imageBase64: order.paymentProofBase64,
                height: 140,
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _handleUploadPaymentProof(order, fromCamera: false),
                    icon: const Icon(AppIcons.photo_library_outlined, size: 16),
                    label: const Text('Unggah Bukti'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _handlePayEWallet(order),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandGreen,
                      foregroundColor: AppColors.textPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Bayar Sekarang'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildProblemReportedNotice(OrderProblemReport report) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                AppIcons.report_problem_rounded,
                color: AppColors.error,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Laporan Masalah (${report.category})',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    report.status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            report.description,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.cyan),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: AppColors.border),
          child,
        ],
      ),
    );
  }

  Widget _buildRow(
    String label,
    String value, {
    bool isTotal = false,
    Color? color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 14 : 13,
              color: isTotal ? AppColors.textPrimary : AppColors.textSecondary,
              fontWeight: isTotal ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: isTotal ? 16 : 13,
              color: color ?? (isTotal ? AppColors.green : AppColors.textPrimary),
              fontWeight: (isTotal || color != null)
                  ? FontWeight.w800
                  : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
