import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../app/routes.dart';
import '../../data/interaction_data.dart';
import '../../services/auth_service.dart';
import '../../services/cart_service.dart';
import '../../services/interaction_service.dart';
import '../../services/medicine_service.dart';
import '../../utils/allergy_checker.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/order_widgets.dart';

/// Halaman Keranjang Belanja
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartService = CartService();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Keranjang Belanja'),
        actions: [
          ListenableBuilder(
            listenable: cartService,
            builder: (context, _) {
              if (cartService.isEmpty) return const SizedBox.shrink();
              return TextButton(
                onPressed: () {
                  _showClearCartDialog(context, cartService);
                },
                child: const Text(
                  'Kosongkan',
                  style: TextStyle(
                    color: AppColors.error,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          cartService,
          AuthService(),
          InteractionService(),
          MedicineService(),
        ]),
        builder: (context, _) {
          if (cartService.isEmpty) {
            return _buildEmptyCart(context);
          }

          final allergies = AuthService().currentUser?.allergies ?? const [];
          final medicineService = MedicineService();
          final allergyMatches = AllergyChecker.checkCart(
            cartService.items,
            allergies,
            medicineLookup: medicineService.getMedicineByIdSync,
          );
          final matchedAllergens = AllergyChecker.uniqueMatchedAllergens(
            allergyMatches,
          );
          final interactionWarnings = InteractionService()
              .checkCartInteractions(
                cartService.items,
                medicineLookup: medicineService.getMedicineByIdSync,
              );

          return Column(
            children: [
              // ── Banner Peringatan & List Item Keranjang ──────────────────
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (matchedAllergens.isNotEmpty)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              AppIcons.warning_amber_rounded,
                              color: AppColors.error,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Ada item yang berpotensi memicu alergi (${matchedAllergens.join(', ')}).',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (interactionWarnings.isNotEmpty)
                      _buildInteractionWarningsBanner(interactionWarnings),
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            value: cartService.allSelected,
                            activeColor: AppColors.cyan,
                            onChanged: (v) =>
                                cartService.selectAll(v ?? false),
                          ),
                          const Text(
                            'Pilih Semua',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${cartService.selectedItems.length}/${cartService.items.length} dipilih',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...cartService.items.map((item) {
                      final itemMatches =
                          AllergyChecker.findMatchingAllergensForCartItem(
                            item,
                            allergies,
                            medicine: medicineService.getMedicineByIdSync(
                              item.medicineId,
                            ),
                          );
                      return CartItemCard(
                        item: item,
                        matchedAllergens: itemMatches,
                        onToggleSelected: (_) =>
                            cartService.toggleItemSelection(item.medicineId),
                        onQuantityChanged: (newQty) {
                          final res = cartService.updateQuantity(
                            item.medicineId,
                            newQty,
                          );
                          if (!res.success) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(res.message),
                                backgroundColor: AppColors.error,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        onDelete: () {
                          cartService.removeFromCart(item.medicineId);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${item.medicineName} dihapus dari keranjang.',
                              ),
                              backgroundColor: AppColors.textPrimary,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      );
                    }),
                  ],
                ),
              ),

              // ── Summary & Checkout Button ────────────────────────────────
              _buildCheckoutBar(context, cartService),
            ],
          );
        },
      ),
    );
  }

  Color _interactionLevelColor(InteractionLevel level) {
    switch (level) {
      case InteractionLevel.none:
        return AppColors.green;
      case InteractionLevel.caution:
        return AppColors.amber;
      case InteractionLevel.moderate:
        return AppColors.orange;
      case InteractionLevel.severe:
        return AppColors.error;
    }
  }

  Widget _buildInteractionWarningsBanner(
    List<CartInteractionWarning> warnings,
  ) {
    final highestLevel = warnings.first.level;
    final headerColor = _interactionLevelColor(highestLevel);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: headerColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: headerColor.withValues(alpha: 0.55),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                highestLevel == InteractionLevel.severe
                    ? AppIcons.dangerous_rounded
                    : AppIcons.compare_arrows_rounded,
                color: headerColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Peringatan Interaksi Obat (${warnings.length})',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: headerColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...warnings.map((w) {
            final color = _interactionLevelColor(w.level);
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${w.item1.medicineName} + ${w.item2.medicineName}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Tingkat: ${w.level.severityLabel}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    w.interaction.description,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  if (w.interaction.recommendation.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Saran: ${w.interaction.recommendation}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: color,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildEmptyCart(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                AppIcons.shopping_bag_outlined,
                size: 72,
                color: AppColors.green,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Keranjang masih kosong',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Yuk cari obat yang kamu butuhkan.',
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Tactile3DButton(
              width: null,
              height: 50,
              borderRadius: 14,
              lipDepth: 4.0,
              onPressed: () {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.catalog,
                  (route) => route.isFirst,
                );
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      AppIcons.search_rounded,
                      size: 19,
                      color: AppColors.textPrimary,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Lihat Katalog',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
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
    );
  }

  Widget _buildCheckoutBar(BuildContext context, CartService cartService) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Subtotal row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total (${cartService.totalItemCount} item)',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  formatRupiah(cartService.selectedSubtotal),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Tombol Lanjut Checkout
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: cartService.selectedItems.isEmpty
                    ? null
                    : () {
                        Navigator.of(context).pushNamed(AppRoutes.checkout);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandGreen,
                  foregroundColor: AppColors.textPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Lanjut Checkout'),
                    SizedBox(width: 8),
                    Icon(AppIcons.arrow_forward_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showClearCartDialog(BuildContext context, CartService cartService) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kosongkan Keranjang?'),
        content: const Text('Semua item di keranjang belanja akan dihapus.'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              cartService.clearCart();
              Navigator.of(dialogContext).pop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );
  }
}
