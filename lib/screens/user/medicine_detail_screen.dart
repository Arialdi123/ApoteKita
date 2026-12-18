import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme.dart';
import '../../app/routes.dart';
import '../../models/medicine.dart';
import '../../services/auth_service.dart';
import '../../services/medicine_service.dart';
import '../../services/cart_service.dart';
import '../../utils/allergy_checker.dart';
import '../../widgets/catalog_widgets.dart';
import '../../widgets/order_widgets.dart';

/// Halaman detail informasi obat.
/// Menerima medicine ID via route arguments.
class MedicineDetailScreen extends StatefulWidget {
  final String? medicineId;

  const MedicineDetailScreen({super.key, this.medicineId});

  @override
  State<MedicineDetailScreen> createState() => _MedicineDetailScreenState();
}

class _MedicineDetailScreenState extends State<MedicineDetailScreen> {
  Medicine? _medicine;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    MedicineService().addListener(_syncRealtimeStock);
  }

  @override
  void dispose() {
    MedicineService().removeListener(_syncRealtimeStock);
    super.dispose();
  }

  void _syncRealtimeStock() {
    if (!mounted || _medicine == null) return;
    final latest = MedicineService().getMedicineByIdSync(_medicine!.id);
    if (latest != null && latest.stock != _medicine!.stock) {
      setState(() => _medicine = latest);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_medicine == null && _isLoading) {
      _loadMedicine();
    }
  }

  Future<void> _loadMedicine() async {
    final args = ModalRoute.of(context)?.settings.arguments;
    final id = widget.medicineId ?? (args is String ? args : null);

    if (id == null || id.isEmpty) {
      setState(() {
        _errorMessage = 'ID obat tidak valid.';
        _isLoading = false;
      });
      return;
    }

    final medicine = await MedicineService().getMedicineById(id);

    if (!mounted) return;

    setState(() {
      _medicine = medicine;
      _isLoading = false;
      if (medicine == null) {
        _errorMessage = 'Obat tidak ditemukan.';
      }
    });
  }

  void _handleAddToCart() {
    if (_medicine == null) return;
    _showQuantityPickerSheet(_medicine!, isBuyNow: false);
  }

  void _ensureItemSelectedForCheckout(String medicineId) {
    final cart = CartService();
    final idx = cart.items.indexWhere((item) => item.medicineId == medicineId);
    if (idx != -1 && !cart.items[idx].isSelected) {
      cart.toggleItemSelection(medicineId);
    }
  }

  void _showCartFeedback(String message, {required bool success}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              success
                  ? AppIcons.check_circle_rounded
                  : AppIcons.error_outline_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (success)
              TextButton(
                onPressed: () {
                  messenger.clearSnackBars();
                  Navigator.of(context).pushNamed(AppRoutes.cart);
                },
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Lihat',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
        backgroundColor: success ? AppColors.green : AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _showQuantityPickerSheet(
    Medicine med, {
    required bool isBuyNow,
  }) async {
    final cartService = CartService();
    final existingQty = cartService.getItemQuantity(med.id);
    final maxAddable = med.stock - existingQty;
    int selectedQty = 1;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final canDecrease = selectedQty > 1;
          final canIncrease = selectedQty < maxAddable;
          final subtotal = med.price * selectedQty;

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                20 + MediaQuery.viewInsetsOf(sheetCtx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Drag handle bar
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

                  // Header ringkasan produk
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Thumbnail 72x72
                      MedicineImage(
                        medicine: med,
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        iconSize: 36,
                        backgroundColor: med.resolvedImageUrl.isNotEmpty
                            ? const Color(0xFFF3FBF8)
                            : AppColors.brandGreen,
                        iconColor: AppColors.textPrimary,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              med.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              med.formattedPrice,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                              ),
                            ),
                            Text(
                              'per ${med.unit}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandGreen
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                existingQty > 0
                                    ? 'Stok: ${med.stock} • Di keranjang: $existingQty'
                                    : 'Stok: ${med.stock}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        icon: const Icon(
                          AppIcons.close_rounded,
                          size: 22,
                          color: AppColors.textSecondary,
                        ),
                        tooltip: 'Tutup',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Divider(height: 1, color: AppColors.border),
                  const SizedBox(height: 18),

                  if (maxAddable <= 0) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            AppIcons.info_outline_rounded,
                            color: AppColors.warning,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Jumlah di keranjang sudah mencapai batas stok (${med.stock} ${med.unit}).',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () {
                          if (isBuyNow) {
                            _ensureItemSelectedForCheckout(med.id);
                          }
                          Navigator.of(sheetCtx).pop();
                          if (!mounted) return;
                          Navigator.of(context).pushNamed(
                            isBuyNow ? AppRoutes.checkout : AppRoutes.cart,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandGreen,
                          foregroundColor: AppColors.textPrimary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: Text(
                          isBuyNow ? 'Lanjut Checkout' : 'Buka Keranjang',
                        ),
                      ),
                    ),
                  ] else ...[
                    // Pemilih jumlah (ala Shopee)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Jumlah',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Maks. pembelian sesuai stok tersedia',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                key: const Key('qty_decrease_button'),
                                onTap: canDecrease
                                    ? () => setSheetState(() => selectedQty--)
                                    : null,
                                borderRadius: const BorderRadius.horizontal(
                                  left: Radius.circular(24),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  child: Icon(
                                    AppIcons.remove_rounded,
                                    size: 18,
                                    color: canDecrease
                                        ? AppColors.textPrimary
                                        : AppColors.disabled,
                                  ),
                                ),
                              ),
                              InkWell(
                                key: const Key('qty_input_tap'),
                                onTap: () async {
                                  final typed = await showDialog<int>(
                                    context: sheetCtx,
                                    builder: (_) => _QuantityInputDialog(
                                      initialQty: selectedQty,
                                      maxQty: maxAddable,
                                    ),
                                  );
                                  if (typed != null && sheetCtx.mounted) {
                                    setSheetState(() => selectedQty = typed);
                                  }
                                },
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minWidth: 36),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      '$selectedQty',
                                      key: const Key('qty_value_text'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              InkWell(
                                key: const Key('qty_increase_button'),
                                onTap: canIncrease
                                    ? () => setSheetState(() => selectedQty++)
                                    : null,
                                borderRadius: const BorderRadius.horizontal(
                                  right: Radius.circular(24),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  child: Icon(
                                    AppIcons.add_rounded,
                                    size: 18,
                                    color: canIncrease
                                        ? AppColors.green
                                        : AppColors.disabled,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Baris Subtotal dinamis
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Subtotal',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            formatRupiah(subtotal),
                            key: const Key('qty_subtotal_text'),
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Satu tombol aksi utama penuh
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        key: const Key('qty_confirm_button'),
                        onPressed: () {
                          final result = cartService.addToCart(
                            med,
                            quantity: selectedQty,
                          );
                          if (!result.success) {
                            Navigator.of(sheetCtx).pop();
                            if (!mounted) return;
                            _showCartFeedback(result.message, success: false);
                            return;
                          }

                          if (isBuyNow) {
                            _ensureItemSelectedForCheckout(med.id);
                            Navigator.of(sheetCtx).pop();
                            if (!mounted) return;
                            Navigator.of(context)
                                .pushNamed(AppRoutes.checkout);
                          } else {
                            Navigator.of(sheetCtx).pop();
                            if (!mounted) return;
                            _showCartFeedback(
                              'Berhasil menambahkan $selectedQty ${med.name} ke keranjang',
                              success: true,
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandGreen,
                          foregroundColor: AppColors.textPrimary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: Text(
                          isBuyNow
                              ? 'Lanjut Checkout ($selectedQty)'
                              : 'Masukkan Keranjang ($selectedQty)',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _handleBuyNow() {
    if (_medicine == null) return;

    if (_medicine!.stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Stok obat habis.'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
      return;
    }

    _showQuantityPickerSheet(_medicine!, isBuyNow: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.green)),
      );
    }

    if (_errorMessage != null || _medicine == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(_errorMessage ?? 'Obat tidak ditemukan.')),
      );
    }

    final hasStock = _medicine!.stock > 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          // ── Sliver App Bar dengan gambar/icon ────────────────────────────
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.arrow_back_ios_new,
                  size: 16,
                  color: AppColors.textPrimary,
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                ),
                child: const CartBadgeIcon(),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: _medicine!.resolvedImageUrl.isNotEmpty
                  ? Container(
                      color: const Color(0xFFF3FBF8),
                      padding: const EdgeInsets.only(top: 32, bottom: 8),
                      child: MedicineImage(
                        medicine: _medicine!,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.contain,
                        iconSize: 60,
                        backgroundColor: const Color(0xFFF3FBF8),
                        iconColor: AppColors.textPrimary,
                      ),
                    )
                  : Container(
                      decoration: const BoxDecoration(color: AppColors.green),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 40),
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: AppColors.textPrimary.withValues(
                                  alpha: 0.08,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _resolveIcon(_medicine!.imageIcon),
                                size: 60,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),

          // ── Content ───────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header info ──────────────────────────────────────────
                  _buildHeader(),

                  // ── Peringatan Alergi Otomatis ───────────────────────────
                  ListenableBuilder(
                    listenable: AuthService(),
                    builder: (context, _) {
                      final allergies =
                          AuthService().currentUser?.allergies ?? const [];
                      final matches =
                          AllergyChecker.findMatchingAllergensForMedicine(
                            _medicine!,
                            allergies,
                          );
                      if (matches.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 16),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.6),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              AppIcons.warning_amber_rounded,
                              color: AppColors.error,
                              size: 24,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Peringatan Alergi',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.error,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Obat ini mengandung/terkait alergen Anda: ${matches.join(', ')}. Konsultasikan dengan apoteker sebelum mengonsumsi.',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.error,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 20),

                  // ── Deskripsi ────────────────────────────────────────────
                  _buildInfoCard(
                    icon: AppIcons.info_outline_rounded,
                    title: 'Deskripsi',
                    content: _medicine!.description,
                    color: AppColors.cyan,
                  ),

                  const SizedBox(height: 12),

                  // ── Indikasi ─────────────────────────────────────────────
                  _buildInfoCard(
                    icon: AppIcons.check_circle_outline_rounded,
                    title: 'Indikasi',
                    content: _medicine!.indication,
                    color: AppColors.green,
                  ),

                  const SizedBox(height: 12),

                  // ── Kandungan ────────────────────────────────────────────
                  _buildInfoCard(
                    icon: AppIcons.science_outlined,
                    title: 'Kandungan',
                    content: _medicine!.ingredients,
                    color: AppColors.cyan,
                  ),

                  const SizedBox(height: 12),

                  // ── Aturan Pakai ─────────────────────────────────────────
                  _buildInfoCard(
                    icon: AppIcons.schedule_rounded,
                    title: 'Aturan Penggunaan',
                    content: _medicine!.dosage,
                    color: AppColors.cyan,
                  ),

                  const SizedBox(height: 12),

                  // ── Efek Samping ─────────────────────────────────────────
                  _buildInfoCard(
                    icon: AppIcons.warning_amber_rounded,
                    title: 'Efek Samping',
                    content: _medicine!.sideEffects,
                    color: AppColors.warning,
                  ),

                  const SizedBox(height: 12),

                  // ── Peringatan ───────────────────────────────────────────
                  _buildWarningCard(),

                  const SizedBox(height: 24),

                  // ── Disclaimer ────────────────────────────────────────────
                  _buildDisclaimer(),
                ],
              ),
            ),
          ),
        ],
      ),

      // ── Bottom Action Bar: Tambah ke Keranjang & Beli Sekarang ───────────
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
        child: Row(
          children: [
            // Tombol + Keranjang (nonaktif & berubah menjadi "Stok Habis" jika stok 0)
            Expanded(
              flex: 1,
              child: OutlinedButton.icon(
                onPressed: hasStock ? _handleAddToCart : null,
                icon: Icon(
                  hasStock
                      ? AppIcons.add_shopping_cart_rounded
                      : AppIcons.inventory_2_outlined,
                  size: 20,
                ),
                label: Text(hasStock ? '+ Keranjang' : 'Stok Habis'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.green,
                  disabledForegroundColor: AppColors.textSecondary,
                  side: BorderSide(
                    color: hasStock ? AppColors.green : AppColors.border,
                    width: 1.5,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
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
            if (hasStock) ...[
              const SizedBox(width: 12),

              // Tombol Beli Sekarang
              Expanded(
                flex: 1,
                child: ElevatedButton(
                  onPressed: _handleBuyNow,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandGreen,
                    foregroundColor: AppColors.textPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Beli Sekarang'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final med = _medicine!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Kategori & Status Resep badge
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.green.withValues(alpha: 0.3)),
              ),
              child: Text(
                med.category,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.green,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (med.requiresPrescription
                        ? AppColors.error
                        : AppColors.cyan)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: (med.requiresPrescription
                          ? AppColors.error
                          : AppColors.cyan)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                med.requiresPrescription
                    ? 'Wajib Resep Dokter'
                    : 'Obat Bebas / Tanpa Resep',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: med.requiresPrescription
                      ? AppColors.error
                      : AppColors.cyan,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Nama obat
        Text(
          med.name,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),

        // Nama generik
        Text(
          med.genericName,
          style: const TextStyle(
            fontSize: 14,
            fontStyle: FontStyle.italic,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),

        // Harga + Stok
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Harga',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  med.formattedPrice,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
                Text(
                  'per ${med.unit}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textHint,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: med.stock > 0
                    ? AppColors.green.withValues(alpha: 0.1)
                    : AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    med.stock > 0 ? AppIcons.check_circle : AppIcons.cancel,
                    size: 16,
                    color: med.stock > 0 ? AppColors.green : AppColors.error,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    med.stock > 0 ? 'Stok: ${med.stock}' : 'Stok Habis',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: med.stock > 0 ? AppColors.green : AppColors.error,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String content,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            content,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWarningCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                AppIcons.error_outline_rounded,
                color: AppColors.error,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                'Peringatan',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _medicine!.warning,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.error.withValues(alpha: 0.8),
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.textHint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.info_outline, size: 16, color: AppColors.textHint),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Informasi ini disediakan untuk tujuan edukasi. Selalu konsultasikan dengan dokter atau apoteker sebelum menggunakan obat.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textHint,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _resolveIcon(String icon) {
    switch (icon) {
      case 'pill':
        return AppIcons.medication_rounded;
      case 'capsule':
        return AppIcons.vaccines_rounded;
      case 'syrup':
        return AppIcons.liquor_rounded;
      case 'tablet':
        return AppIcons.circle_outlined;
      case 'cream':
        return AppIcons.clean_hands_rounded;
      default:
        return AppIcons.medication_liquid_rounded;
    }
  }
}

class _QuantityInputDialog extends StatefulWidget {
  final int initialQty;
  final int maxQty;

  const _QuantityInputDialog({
    required this.initialQty,
    required this.maxQty,
  });

  @override
  State<_QuantityInputDialog> createState() => _QuantityInputDialogState();
}

class _QuantityInputDialogState extends State<_QuantityInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialQty}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_controller.text.trim()) ?? widget.initialQty;
    final clamped = parsed.clamp(1, widget.maxQty);
    Navigator.of(context).pop(clamped);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Masukkan Jumlah',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          hintText: '1 - ${widget.maxQty}',
          helperText: 'Maksimal ${widget.maxQty} sesuai sisa stok',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.brandGreen,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
          ),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
