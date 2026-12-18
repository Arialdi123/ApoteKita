import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../app/routes.dart';
import '../../models/user.dart';
import '../../models/medicine.dart';
import '../../models/order.dart';
import '../../models/consultation.dart';
import '../../services/article_service.dart';
import '../../services/auth_service.dart';
import '../../services/consultation_service.dart';
import '../../services/interaction_service.dart';
import '../../services/medicine_service.dart';
import '../../services/order_service.dart';
import '../../services/receipt_pdf_service.dart';
import 'admin_content_tab.dart';
import '../../widgets/auth_widgets.dart';
import '../../widgets/order_widgets.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/notification_bell_icon.dart';

/// Dashboard Khusus Role ADMIN
/// Mencakup seluruh fitur README Bab 8:
/// 1. Ringkasan Manajemen & Laporan Penjualan/Kinerja
/// 2. Manajemen Data Obat (CRUD lengkap: Tambah, Edit, Hapus, sinkron ke Katalog User)
/// 3. Manajemen Transaksi Apotek
/// 4. Manajemen Pengguna & Role (Pengguna, Pegawai, Apoteker, Admin)
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;
    final pages = [
      _AdminReportTab(
        onSwitchTab: (idx) => setState(() => _selectedIndex = idx),
        onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      const _AdminMedicineCrudTab(),
      const _AdminTransactionsTab(),
      const _AdminUsersManagementTab(),
      const AdminContentTab(),
    ];

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              UserAccountsDrawerHeader(
                decoration: const BoxDecoration(color: AppColors.cyan),
                accountName: Text(user?.name ?? 'Admin ApoteKita'),
                accountEmail: Text(user?.email ?? 'admin@apotekkita.com'),
                currentAccountPicture: const CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Icon(
                    AppIcons.admin_panel_settings_rounded,
                    color: AppColors.cyan,
                    size: 32,
                  ),
                ),
              ),
              for (final item in [
                (0, 'Dashboard & Analitik', AppIcons.analytics_rounded),
                (1, 'Manajemen Data Obat', AppIcons.medication_rounded),
                (2, 'Manajemen Transaksi', AppIcons.receipt_long_rounded),
                (3, 'Manajemen Pengguna', AppIcons.manage_accounts_rounded),
                (4, 'Konten Edukasi & Interaksi', AppIcons.library_books_rounded),
              ])
                ListTile(
                  leading: Icon(
                    item.$3,
                    color: _selectedIndex == item.$1
                        ? AppColors.cyan
                        : AppColors.textSecondary,
                  ),
                  title: Text(
                    item.$2,
                    style: TextStyle(
                      fontWeight: _selectedIndex == item.$1
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                  selected: _selectedIndex == item.$1,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedIndex = item.$1);
                  },
                ),
              const Spacer(),
              const Divider(),
              ListTile(
                leading: const Icon(
                  AppIcons.logout_rounded,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Keluar Admin',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  showLogoutConfirmDialog(context);
                },
              ),
            ],
          ),
        ),
      ),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: CurvedFooterBar(
        selectedIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        items: const [
          CurvedFooterItem(
            icon: AppIcons.analytics_rounded,
            activeIcon: AppIcons.analytics_rounded,
            label: 'Laporan',
          ),
          CurvedFooterItem(
            icon: AppIcons.medication_rounded,
            activeIcon: AppIcons.medication_rounded,
            label: 'Data Obat',
          ),
          CurvedFooterItem(
            icon: AppIcons.receipt_long_rounded,
            activeIcon: AppIcons.receipt_long_rounded,
            label: 'Transaksi',
          ),
          CurvedFooterItem(
            icon: AppIcons.manage_accounts_rounded,
            activeIcon: AppIcons.manage_accounts_rounded,
            label: 'Pengguna',
          ),
          CurvedFooterItem(
            icon: AppIcons.library_books_rounded,
            activeIcon: AppIcons.library_books_rounded,
            label: 'Konten',
          ),
        ],
      ),
    );
  }
}

// ─── Tab 1: Ringkasan Manajemen & Laporan Penjualan/Kinerja ───────────────────
class _AdminReportTab extends StatelessWidget {
  final ValueChanged<int> onSwitchTab;
  final VoidCallback onOpenDrawer;

  const _AdminReportTab({
    required this.onSwitchTab,
    required this.onOpenDrawer,
  });

  void _logout(BuildContext context) {
    showLogoutConfirmDialog(context);
  }

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final medService = MedicineService();
    final orderService = OrderService();
    final consultService = ConsultationService();

    return ListenableBuilder(
      listenable: Listenable.merge([
        authService,
        medService,
        orderService,
        consultService,
      ]),
      builder: (context, _) {
        final orders = orderService.orders;
        final meds = medService.medicinesList;
        final users = authService.allUsers
            .where((u) => u.role != UserRole.pegawai)
            .toList();
        final customerCount =
            users.where((u) => u.role == UserRole.user).length;
        final staffCount = users.length - customerCount;

        final validOrders = orders
            .where((o) => o.orderStatus != OrderStatus.cancelled)
            .toList();
        final paidRevenue = validOrders
            .where((o) => o.paymentStatus == PaymentStatus.paid)
            .fold<int>(0, (s, o) => s + o.total);
        final unpaidRevenue = validOrders
            .where((o) => o.paymentStatus == PaymentStatus.pending)
            .fold<int>(0, (s, o) => s + o.total);
        final completedCount = orders
            .where((o) => o.orderStatus == OrderStatus.completed)
            .length;

        // Pertumbuhan 7 hari terakhir vs 7 hari sebelumnya
        final now = DateTime.now();
        final last7Cutoff = now.subtract(const Duration(days: 7));
        final prev7Cutoff = now.subtract(const Duration(days: 14));
        final last7Rev = validOrders
            .where((o) => o.createdAt.isAfter(last7Cutoff))
            .fold<int>(0, (s, o) => s + o.total);
        final prev7Rev = validOrders
            .where(
              (o) =>
                  o.createdAt.isAfter(prev7Cutoff) &&
                  o.createdAt.isBefore(last7Cutoff),
            )
            .fold<int>(0, (s, o) => s + o.total);
        final growthPct = prev7Rev == 0
            ? (last7Rev > 0 ? 100.0 : 0.0)
            : ((last7Rev - prev7Rev) / prev7Rev) * 100.0;

        // Penjualan harian 7 hari terakhir untuk grafik
        final List<({String day, int total})> weeklyBars = List.generate(7, (i) {
          final target = now.subtract(Duration(days: 6 - i));
          final dayTotal = validOrders
              .where(
                (o) =>
                    o.createdAt.year == target.year &&
                    o.createdAt.month == target.month &&
                    o.createdAt.day == target.day,
              )
              .fold<int>(0, (s, o) => s + o.total);
          const dayNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
          return (day: dayNames[target.weekday - 1], total: dayTotal);
        });
        final maxWeeklyBar = weeklyBars.fold<int>(
          1,
          (m, b) => b.total > m ? b.total : m,
        );

        // Produk terlaris
        final productSales = <String, int>{};
        for (final o in validOrders) {
          for (final item in o.items) {
            productSales[item.medicineName] =
                (productSales[item.medicineName] ?? 0) + item.quantity;
          }
        }
        final topProducts = productSales.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final top5Products = topProducts.take(5).toList();

        // Aktivitas apoteker
        final validatedPrescriptions = consultService.prescriptions
            .where((p) => p.status != PrescriptionStatus.pending)
            .length;
        final activeConsultations = consultService.activeThreadCount;

        final onlinePayCount = orders
            .where(
              (o) =>
                  o.paymentMethod == PaymentMethod.payNow ||
                  o.paymentMethod == PaymentMethod.bankTransfer ||
                  o.paymentMethod == PaymentMethod.eWallet ||
                  o.paymentMethod == PaymentMethod.qris ||
                  o.paymentMethod == PaymentMethod.dana,
            )
            .length;
        final cashCodCount = orders
            .where(
              (o) =>
                  o.paymentMethod == PaymentMethod.payAtPharmacy ||
                  o.paymentMethod == PaymentMethod.cod,
            )
            .length;

        final criticalCount = medService.criticalStockMedicines.length;
        final outCount = medService.outOfStockMedicines.length;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Menu Sidebar',
              icon: const Icon(AppIcons.menu_rounded),
              onPressed: onOpenDrawer,
            ),
            title: const Text('Dashboard Admin'),
            actions: [
              const NotificationBellIcon(),
              IconButton(
                tooltip: 'Ekspor Laporan PDF',
                onPressed: () async {
                  await ReceiptPdfService.downloadOrPrintAdminReport(
                    periodLabel: 'Semua Periode',
                    paidRevenue: paidRevenue,
                    unpaidRevenue: unpaidRevenue,
                    totalOrders: orders.length,
                    completedOrders: completedCount,
                    totalCustomers: customerCount,
                    totalStaff: staffCount,
                    lowStockCount: criticalCount,
                    outOfStockCount: outCount,
                    validatedPrescriptions: validatedPrescriptions,
                    activeConsultations: activeConsultations,
                    topProducts: top5Products,
                    paymentBreakdown: {
                      'Bayar Sekarang (Midtrans / Online)': onlinePayCount,
                      'Bayar di Apotek': cashCodCount,
                    },
                  );
                },
                icon: const Icon(AppIcons.picture_as_pdf_rounded),
              ),
              IconButton(
                tooltip: 'Sinkronkan Firestore',
                onPressed: () {
                  authService.syncUsersFromFirestore();
                  medService.initFirestoreSync();
                  orderService.initFirestoreSync();
                  ArticleService().initFirestoreSync();
                  InteractionService().initFirestoreSync();
                  AppFeedback.showInfo(
                    context,
                    'Seluruh data sistem disinkronkan.',
                  );
                },
                icon: const Icon(AppIcons.sync_rounded),
              ),
              IconButton(
                tooltip: 'Keluar Admin',
                onPressed: () => _logout(context),
                icon: const Icon(
                  AppIcons.logout_rounded,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Revenue Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TOTAL PENDAPATAN LUNAS APOTEK',
                        style: TextStyle(
                          color: AppColors.textPrimary.withValues(alpha: 0.78),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formatRupiah(paidRevenue),
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${growthPct >= 0 ? '+' : ''}${growthPct.toStringAsFixed(0)}% (7h)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: growthPct >= 0
                                    ? AppColors.green
                                    : AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Piutang / Menunggu Bayar: ${formatRupiah(unpaidRevenue)}',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(
                            '$completedCount Selesai',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (criticalCount > 0 || outCount > 0) ...[
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: () => onSwitchTab(1),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            AppIcons.warning_amber_rounded,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Peringatan Stok: $criticalCount obat menipis & $outCount obat habis! Ketuk untuk kelola stok.',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // 4 KPI Cards
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.55,
                  children: [
                    _AdminMetricCard(
                      label: 'Produk Obat',
                      value: '${meds.length} Item',
                      icon: AppIcons.medication_rounded,
                      color: AppColors.green,
                      onTap: () => onSwitchTab(1),
                    ),
                    _AdminMetricCard(
                      label: 'Total Transaksi',
                      value: '${orders.length} Order',
                      icon: AppIcons.receipt_long_rounded,
                      color: AppColors.cyan,
                      onTap: () => onSwitchTab(2),
                    ),
                    _AdminMetricCard(
                      label: 'Pelanggan / Staf',
                      value: '$customerCount / $staffCount',
                      icon: AppIcons.people_alt_rounded,
                      color: AppColors.cyan,
                      onTap: () => onSwitchTab(3),
                    ),
                    _AdminMetricCard(
                      label: 'Stok Menipis / Habis',
                      value: '$criticalCount / $outCount',
                      icon: AppIcons.warning_amber_rounded,
                      color: AppColors.error,
                      onTap: () => onSwitchTab(1),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Grafik Penjualan Mingguan
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Grafik Penjualan 7 Hari Terakhir',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 132,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: weeklyBars.map((b) {
                            final ratio = b.total / maxWeeklyBar;
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      b.total > 0
                                          ? '${(b.total / 1000).round()}k'
                                          : '0',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 300,
                                      ),
                                      height: (64 * ratio).clamp(6.0, 64.0),
                                      decoration: BoxDecoration(
                                        color: b.total > 0
                                            ? AppColors.cyan
                                            : AppColors.border,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      b.day,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Produk Terlaris & Aktivitas Apoteker
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Produk Terlaris & Aktivitas Apoteker',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Divider(height: 20, color: AppColors.border),
                      _ReportRow(
                        label: 'Resep Divalidasi Apoteker',
                        value: '$validatedPrescriptions resep',
                      ),
                      const SizedBox(height: 6),
                      _ReportRow(
                        label: 'Sesi Chat Konsultasi Aktif',
                        value: '$activeConsultations sesi',
                      ),
                      const Divider(height: 20, color: AppColors.border),
                      if (top5Products.isEmpty)
                        const Text(
                          'Belum ada produk terjual.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else
                        ...top5Products.map(
                          (e) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: _ReportRow(
                              label: e.key,
                              value: '${e.value} terjual',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Laporan Kinerja Metode Pembayaran
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Laporan Metode Pembayaran & Kinerja',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Divider(height: 20, color: AppColors.border),
                      _ReportRow(
                        label: 'Bayar Sekarang (Midtrans / Online)',
                        value: '$onlinePayCount transaksi',
                      ),
                      const SizedBox(height: 8),
                      _ReportRow(
                        label: 'Bayar di Apotek',
                        value: '$cashCodCount transaksi',
                      ),
                      const Divider(height: 20, color: AppColors.border),
                      _ReportRow(
                        label: 'Tingkat Penyelesaian Pesanan',
                        value: orders.isEmpty
                            ? '0%'
                            : '${((completedCount / orders.length) * 100).toStringAsFixed(0)}%',
                        highlight: true,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Peringatan Stok Kritis
                const Text(
                  'Pemantauan Stok Obat Terendah',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...(List<Medicine>.from(meds)
                      ..sort((a, b) => a.stock.compareTo(b.stock)))
                    .take(4)
                    .map(
                      (m) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: AppColors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            dense: true,
                            title: Text(
                              m.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${m.category} • ${m.formattedPrice}',
                            ),
                            trailing: Text(
                              'Stok: ${m.stock}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: m.stock <= 20
                                    ? AppColors.error
                                    : AppColors.green,
                              ),
                            ),
                            onTap: () => onSwitchTab(1),
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─── Tab 2: Manajemen Data Obat (CRUD Lengkap) ───────────────────────────────
class _AdminMedicineCrudTab extends StatefulWidget {
  const _AdminMedicineCrudTab();

  @override
  State<_AdminMedicineCrudTab> createState() => _AdminMedicineCrudTabState();
}

class _AdminMedicineCrudTabState extends State<_AdminMedicineCrudTab> {
  String _query = '';
  String _selectedCat = MedicineCategory.all;
  StockFilterOption _stockFilter = StockFilterOption.all;
  MedicineSortOption _sortOption = MedicineSortOption.defaultOrder;

  void _openMedicineForm(BuildContext context, {Medicine? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final genericCtrl = TextEditingController(
      text: existing?.genericName.isNotEmpty == true
          ? existing!.genericName
          : (existing?.ingredients ?? ''),
    );
    final priceCtrl = TextEditingController(
      text: existing != null ? '${existing.price}' : '',
    );
    final stockCtrl = TextEditingController(
      text: existing != null ? '${existing.stock}' : '50',
    );
    final unitCtrl = TextEditingController(
      text: existing?.unit ?? 'Strip @10 Tablet',
    );
    final descCtrl = TextEditingController(
      text: existing?.description ?? 'Obat berkualitas terjamin di ApoteKita.',
    );
    final indicationCtrl = TextEditingController(
      text: existing?.indication ?? 'Sesuai indikasi medis.',
    );
    final dosageCtrl = TextEditingController(
      text: existing?.dosage ?? 'Dewasa: 3x sehari 1 tablet sesudah makan.',
    );
    final sideEffectsCtrl = TextEditingController(
      text: existing?.sideEffects ?? 'Jarang terjadi efek samping ringan.',
    );
    final warningCtrl = TextEditingController(
      text: existing?.warning ?? 'Simpan di tempat sejuk dan kering.',
    );

    final categories = MedicineCategory.allCategories
        .where((c) => c != MedicineCategory.all)
        .toList();
    String selectedCategory =
        (existing != null && categories.contains(existing.category))
        ? existing.category
        : categories.first;
    bool requiresPrescription = existing?.requiresPrescription ?? false;

    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(modalCtx).size.height * 0.88,
            ),
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null ? 'Tambah Obat Baru' : 'Edit Data Obat',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Nama Obat'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Nama obat wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategory,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Kategori Obat',
                      ),
                      items: categories
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setModalState(() => selectedCategory = v);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Harga (Rp)',
                            ),
                            validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0
                                ? 'Harga tidak valid'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: stockCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Stok',
                            ),
                            validator: (v) => int.tryParse(v ?? '') == null
                                ? 'Stok wajib angka'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: unitCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Kemasan / Satuan',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: genericCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Komposisi / Kandungan Aktif',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi Obat',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: indicationCtrl,
                      decoration: const InputDecoration(labelText: 'Indikasi'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: dosageCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Dosis & Aturan Pakai',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: sideEffectsCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Efek Samping',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: warningCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Peringatan & Penyimpanan',
                      ),
                    ),
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: requiresPrescription,
                      title: const Text(
                        'Wajib Resep Dokter',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      onChanged: (val) => setModalState(
                        () => requiresPrescription = val ?? false,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          final med = Medicine(
                            id: existing?.id ?? '',
                            name: nameCtrl.text.trim(),
                            category: selectedCategory,
                            price: int.parse(priceCtrl.text.trim()),
                            stock: int.parse(stockCtrl.text.trim()),
                            imageIcon: existing?.imageIcon ?? 'pill',
                            description: descCtrl.text.trim(),
                            indication: indicationCtrl.text.trim(),
                            ingredients: genericCtrl.text.trim(),
                            dosage: dosageCtrl.text.trim(),
                            sideEffects: sideEffectsCtrl.text.trim(),
                            warning: warningCtrl.text.trim(),
                            genericName: genericCtrl.text.trim(),
                            unit: unitCtrl.text.trim(),
                            requiresPrescription: requiresPrescription,
                            keywords: nameCtrl.text.trim().toLowerCase().split(
                              ' ',
                            ),
                          );

                          if (existing == null) {
                            await MedicineService().addMedicine(med);
                          } else {
                            await MedicineService().updateMedicine(med);
                          }

                          if (!modalCtx.mounted) return;
                          Navigator.of(modalCtx).pop();
                          if (!context.mounted) return;
                          AppFeedback.showSuccess(
                            context,
                            existing == null
                                ? 'Obat baru berhasil ditambahkan ke Katalog!'
                                : 'Data obat berhasil diperbarui!',
                          );
                        },
                        child: Text(
                          existing == null ? 'Tambah Obat' : 'Simpan Perubahan',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, Medicine m) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Obat?'),
        content: Text('Hapus "${m.name}" dari katalog ApoteKita?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              await MedicineService().deleteMedicine(m.id);
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (!context.mounted) return;
              AppFeedback.showInfo(context, '${m.name} telah dihapus.');
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final medService = MedicineService();

    return ListenableBuilder(
      listenable: medService,
      builder: (context, _) {
        final filtered = medService.searchAndFilter(
          source: medService.medicinesList,
          query: _query,
          category: _selectedCat,
          stockFilter: _stockFilter,
          sortOption: _sortOption,
        );

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: const Text('Manajemen Data Obat'),
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab_admin_add_med',
            backgroundColor: AppColors.brandGreen,
            foregroundColor: AppColors.textPrimary,
            onPressed: () => _openMedicineForm(context),
            icon: const Icon(AppIcons.add_rounded),
            label: const Text(
              'Tambah Obat',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama atau kategori obat...',
                    prefixIcon: Icon(AppIcons.search_rounded),
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: MedicineCategory.allCategories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final cat = MedicineCategory.allCategories[i];
                    final selected = _selectedCat == cat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      selectedColor: AppColors.green,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: selected ? Colors.white : AppColors.textPrimary,
                      ),
                      onSelected: (_) => setState(() => _selectedCat = cat),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: StockFilterOption.values.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (context, i) {
                            final opt = StockFilterOption.values[i];
                            return ChoiceChip(
                              label: Text(
                                opt.label,
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: _stockFilter == opt,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) =>
                                  setState(() => _stockFilter = opt),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<MedicineSortOption>(
                      tooltip: 'Urutkan Obat',
                      initialValue: _sortOption,
                      onSelected: (opt) => setState(() => _sortOption = opt),
                      itemBuilder: (_) => MedicineSortOption.values
                          .map(
                            (o) => PopupMenuItem(value: o, child: Text(o.label)),
                          )
                          .toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.sort_rounded,
                              size: 16,
                              color: AppColors.cyan,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Urutkan',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final m = filtered[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.green.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              resolveMedicineIcon(m.imageIcon),
                              color: AppColors.green,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '${m.category} • ${m.formattedPrice} • Stok: ${m.stock}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit',
                            onPressed: () =>
                                _openMedicineForm(context, existing: m),
                            icon: const Icon(
                              AppIcons.edit_outlined,
                              color: AppColors.cyan,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            onPressed: () => _confirmDelete(context, m),
                            icon: const Icon(
                              AppIcons.delete_outline_rounded,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─── Tab 3: Manajemen Transaksi Sistem ───────────────────────────────────────
class _AdminTransactionsTab extends StatelessWidget {
  const _AdminTransactionsTab();

  @override
  Widget build(BuildContext context) {
    final orderService = OrderService();

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final orders = orderService.orders;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: const Text('Manajemen Transaksi'),
          ),
          body: orders.isEmpty
              ? const Center(child: Text('Belum ada data transaksi.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final o = orders[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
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
                              Expanded(
                                child: Text(
                                  '${o.id} (${formatRupiah(o.total)})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              PopupMenuButton<OrderStatus>(
                                tooltip: 'Ubah Status Pesanan',
                                onSelected: (st) {
                                  orderService.updateOrderStatus(o.id, st);
                                  AppFeedback.showSuccess(
                                    context,
                                    'Status ${o.id} diubah ke ${st.label}.',
                                  );
                                },
                                itemBuilder: (_) => OrderStatus.values
                                    .map(
                                      (s) => PopupMenuItem(
                                        value: s,
                                        child: Text(s.label),
                                      ),
                                    )
                                    .toList(),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: o.orderStatus.color.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        o.orderStatus.label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: o.orderStatus.color,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        AppIcons.arrow_drop_down,
                                        size: 16,
                                        color: o.orderStatus.color,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'User: ${o.userId} • ${o.pickupMethod.label} • ${o.paymentMethod.label} (${o.paymentStatus.label})',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            o.items
                                .map((e) => '${e.quantity}x ${e.medicineName}')
                                .join(', '),
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: DownloadReceiptButton(
                                  order: o,
                                  compact: true,
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    Navigator.of(context).pushNamed(
                                      AppRoutes.orderDetail,
                                      arguments: o.id,
                                    ),
                                icon: const Icon(
                                  AppIcons.visibility_outlined,
                                  size: 16,
                                ),
                                label: const Text('Detail'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 38),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (o.paymentStatus != PaymentStatus.paid &&
                              o.orderStatus != OrderStatus.cancelled) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  orderService.updatePaymentStatus(
                                    o.id,
                                    PaymentStatus.paid,
                                  );
                                  AppFeedback.showSuccess(
                                    context,
                                    'Transaksi ${o.id} ditandai Lunas.',
                                  );
                                },
                                icon: const Icon(
                                  AppIcons.check_circle_outline_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Konfirmasi Pembayaran Lunas',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

// ─── Tab 4: Manajemen Pengguna & Role (Pengguna, Apoteker, Admin) ────────────
class _AdminUsersManagementTab extends StatefulWidget {
  const _AdminUsersManagementTab();

  @override
  State<_AdminUsersManagementTab> createState() =>
      _AdminUsersManagementTabState();
}

class _AdminUsersManagementTabState extends State<_AdminUsersManagementTab> {
  static const List<UserRole> _visibleRoles = [
    UserRole.user,
    UserRole.apoteker,
    UserRole.admin,
  ];

  UserRole? _roleFilter;

  Color _roleColor(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return AppColors.textPrimary;
      case UserRole.apoteker:
        return AppColors.cyan;
      case UserRole.pegawai:
        return AppColors.cyan;
      case UserRole.user:
        return AppColors.green;
    }
  }

  void _showEditUserSheet(BuildContext context, User user) {
    final nameCtrl = TextEditingController(text: user.name);
    final emailCtrl = TextEditingController(text: user.email);
    final phoneCtrl = TextEditingController(text: user.phone);
    UserRole selectedRole = user.role;
    bool isActive = user.isActive;
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Edit Data Pengguna',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Lengkap',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Nama wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Login',
                      ),
                      validator: (v) => (v == null || !v.contains('@'))
                          ? 'Email tidak valid'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Nomor Telepon',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<UserRole>(
                      initialValue: _visibleRoles.contains(selectedRole)
                          ? selectedRole
                          : UserRole.user,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Role Akun'),
                      items: _visibleRoles
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text(
                                '${r.label} — ${r.subtitle}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (r) {
                        if (r != null) setModalState(() => selectedRole = r);
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Status Akun Aktif'),
                      value: isActive,
                      onChanged: (v) => setModalState(() => isActive = v),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        await AuthService().updateManagedUser(
                          userId: user.id,
                          name: nameCtrl.text,
                          email: emailCtrl.text,
                          phone: phoneCtrl.text,
                          role: selectedRole,
                          isActive: isActive,
                        );
                        if (!modalCtx.mounted) return;
                        Navigator.pop(modalCtx);
                        if (!context.mounted) return;
                        AppFeedback.showSuccess(
                          context,
                          'Data pengguna berhasil diperbarui.',
                        );
                      },
                      child: const Text('Simpan Perubahan'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showAddUserSheet(BuildContext context) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController(text: '123456');
    UserRole selectedRole = UserRole.apoteker;
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Tambah Akun Pengguna / Staf',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Lengkap',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Nama wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Login',
                      ),
                      validator: (v) => (v == null || !v.contains('@'))
                          ? 'Email tidak valid'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Nomor Telepon',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: passCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Password Awal',
                      ),
                      validator: (v) => (v == null || v.length < 6)
                          ? 'Minimal 6 karakter'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<UserRole>(
                      initialValue: _visibleRoles.contains(selectedRole)
                          ? selectedRole
                          : UserRole.user,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Role Akun'),
                      items: _visibleRoles
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text(
                                '${r.label} — ${r.subtitle}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (r) {
                        if (r != null) setModalState(() => selectedRole = r);
                      },
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          final res = await AuthService().addManagedUser(
                            name: nameCtrl.text,
                            email: emailCtrl.text,
                            phone: phoneCtrl.text,
                            password: passCtrl.text,
                            role: selectedRole,
                          );
                          if (!modalCtx.mounted) return;
                          if (res.success) {
                            Navigator.of(modalCtx).pop();
                            if (context.mounted) {
                              AppFeedback.showSuccess(
                                context,
                                res.message ?? 'Akun ditambahkan.',
                              );
                            }
                          } else {
                            AppFeedback.showError(
                              context,
                              res.message ?? 'Gagal menambah akun.',
                            );
                          }
                        },
                        child: const Text('Simpan Akun'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();

    return ListenableBuilder(
      listenable: authService,
      builder: (context, _) {
        final current = authService.currentUser;
        final users = authService.allUsers.where((u) {
          if (u.role == UserRole.pegawai) return false;
          if (_roleFilter == null) return true;
          return u.role == _roleFilter;
        }).toList();

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: const Text('Manajemen Pengguna & Role'),
            actions: [
              IconButton(
                tooltip: 'Ubah Password Admin',
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.changePassword),
                icon: const Icon(AppIcons.lock_outline),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab_admin_add_user',
            backgroundColor: AppColors.textPrimary,
            foregroundColor: Colors.white,
            onPressed: () => _showAddUserSheet(context),
            icon: const Icon(AppIcons.person_add_alt_1_rounded),
            label: const Text(
              'Tambah Akun',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: Column(
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      label: const Text('Semua'),
                      selected: _roleFilter == null,
                      onSelected: (_) => setState(() => _roleFilter = null),
                    ),
                    const SizedBox(width: 8),
                    ..._visibleRoles.map(
                      (r) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(r.label),
                          selected: _roleFilter == r,
                          onSelected: (_) => setState(() => _roleFilter = r),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final u = users[index];
                    final color = _roleColor(u.role);
                    final isSelf = current?.id == u.id;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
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
                              CircleAvatar(
                                backgroundColor: color.withValues(alpha: 0.12),
                                child: Text(
                                  u.name.isNotEmpty
                                      ? u.name[0].toUpperCase()
                                      : 'U',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${u.name}${isSelf ? " (Anda)" : ""}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      '${u.email}${u.isActive ? '' : ' • NONAKTIF'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: u.isActive
                                            ? AppColors.textSecondary
                                            : AppColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              PopupMenuButton<UserRole>(
                                tooltip: 'Ubah Role',
                                onSelected: (newRole) async {
                                  await authService.updateUserRole(
                                    u.id,
                                    newRole,
                                  );
                                  if (!context.mounted) return;
                                  AppFeedback.showSuccess(
                                    context,
                                    'Role ${u.name} diubah ke ${newRole.label}.',
                                  );
                                },
                                itemBuilder: (_) => _visibleRoles
                                    .map(
                                      (r) => PopupMenuItem(
                                        value: r,
                                        child: Text('Set sebagai ${r.label}'),
                                      ),
                                    )
                                    .toList(),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        u.role.label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: color,
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        AppIcons.arrow_drop_down,
                                        size: 16,
                                        color: color,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 16, color: AppColors.border),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _showEditUserSheet(context, u),
                                icon: const Icon(
                                  AppIcons.edit_outlined,
                                  size: 15,
                                  color: AppColors.cyan,
                                ),
                                label: const Text(
                                  'Edit',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.cyan,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  side: BorderSide(
                                    color: AppColors.cyan.withValues(alpha: 0.4),
                                  ),
                                ),
                              ),
                              if (!isSelf) ...[
                                const SizedBox(width: 8),
                                Text(
                                  u.isActive ? 'Aktif' : 'Nonaktif',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: u.isActive
                                        ? AppColors.green
                                        : AppColors.error,
                                  ),
                                ),
                                Switch.adaptive(
                                  value: u.isActive,
                                  activeTrackColor: AppColors.green,
                                  onChanged: (val) async {
                                    await authService.toggleUserActive(
                                      u.id,
                                      val,
                                    );
                                    if (!context.mounted) return;
                                    AppFeedback.showInfo(
                                      context,
                                      val
                                          ? 'Akun ${u.name} diaktifkan.'
                                          : 'Akun ${u.name} dinonaktifkan.',
                                    );
                                  },
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: 'Hapus Akun',
                                  constraints: const BoxConstraints(),
                                  padding: const EdgeInsets.all(6),
                                  onPressed: () async {
                                    await authService.deleteManagedUser(u.id);
                                    if (!context.mounted) return;
                                    AppFeedback.showInfo(
                                      context,
                                      'Akun ${u.name} dihapus.',
                                    );
                                  },
                                  icon: const Icon(
                                    AppIcons.delete_outline_rounded,
                                    size: 20,
                                    color: AppColors.error,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _AdminMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 24),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _ReportRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: highlight
                  ? AppColors.textPrimary
                  : AppColors.textSecondary,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: highlight ? AppColors.green : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
