import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../app/routes.dart';
import '../../models/order.dart';
import '../../models/medicine.dart';
import '../../models/consultation.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../services/medicine_service.dart';
import '../../services/consultation_service.dart';
import '../../widgets/auth_widgets.dart';
import '../../widgets/order_widgets.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/notification_bell_icon.dart';
import '../../widgets/prescription_image_preview.dart';
import '../user/consultation_tab.dart';

/// Dashboard Khusus Role APOTEKER
/// Mencakup: Ringkasan Operasional & Keuangan, Validasi Resep, Chat Konsultasi,
/// Manajemen Pesanan Masuk, dan Pemantauan Stok Obat.
class ApotekerDashboardScreen extends StatefulWidget {
  const ApotekerDashboardScreen({super.key});

  @override
  State<ApotekerDashboardScreen> createState() =>
      _ApotekerDashboardScreenState();
}

class _ApotekerDashboardScreenState extends State<ApotekerDashboardScreen> {
  int _selectedIndex = 0;
  int _resepChatSubTab = 0;
  int _ordersStockSubTab = 0;

  void _switchTab(int tabIdx, {int subTab = 0}) {
    setState(() {
      _selectedIndex = tabIdx;
      if (tabIdx == 1) _resepChatSubTab = subTab;
      if (tabIdx == 2) _ordersStockSubTab = subTab;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _ApotekerHomeTab(
        onSwitchTab: (idx, {int subTab = 0}) =>
            _switchTab(idx, subTab: subTab),
      ),
      _ApotekerResepChatTab(initialSubTab: _resepChatSubTab),
      _ApotekerOrdersStockTab(initialSubTab: _ordersStockSubTab),
      const _ApotekerProfileTab(),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: CurvedFooterBar(
        selectedIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        items: const [
          CurvedFooterItem(
            icon: AppIcons.dashboard_rounded,
            activeIcon: AppIcons.dashboard_rounded,
            label: 'Dashboard',
          ),
          CurvedFooterItem(
            icon: AppIcons.assignment_ind_rounded,
            activeIcon: AppIcons.assignment_ind_rounded,
            label: 'Resep & Chat',
          ),
          CurvedFooterItem(
            icon: AppIcons.medication_rounded,
            activeIcon: AppIcons.medication_rounded,
            label: 'Pesanan & Stok',
          ),
          CurvedFooterItem(
            icon: AppIcons.person_rounded,
            activeIcon: AppIcons.person_rounded,
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

// ─── Tab 1: Ringkasan Operasional & Keuangan Apoteker ─────────────────────────
class _ApotekerHomeTab extends StatefulWidget {
  final void Function(int tabIdx, {int subTab}) onSwitchTab;

  const _ApotekerHomeTab({required this.onSwitchTab});

  @override
  State<_ApotekerHomeTab> createState() => _ApotekerHomeTabState();
}

enum _FinancePeriod { daily, weekly, monthly, all }

class _ApotekerHomeTabState extends State<_ApotekerHomeTab> {
  _FinancePeriod _period = _FinancePeriod.all;

  List<Order> _filterOrdersByPeriod(List<Order> orders) {
    final now = DateTime.now();
    switch (_period) {
      case _FinancePeriod.daily:
        return orders
            .where(
              (o) =>
                  o.createdAt.year == now.year &&
                  o.createdAt.month == now.month &&
                  o.createdAt.day == now.day,
            )
            .toList();
      case _FinancePeriod.weekly:
        final cutoff = now.subtract(const Duration(days: 7));
        return orders.where((o) => o.createdAt.isAfter(cutoff)).toList();
      case _FinancePeriod.monthly:
        return orders
            .where(
              (o) =>
                  o.createdAt.year == now.year &&
                  o.createdAt.month == now.month,
            )
            .toList();
      case _FinancePeriod.all:
        return orders;
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderService();
    final medService = MedicineService();
    final consultService = ConsultationService();
    final user = AuthService().currentUser;

    return ListenableBuilder(
      listenable: Listenable.merge([orderService, medService, consultService]),
      builder: (context, _) {
        final orders = orderService.orders;
        final periodOrders = _filterOrdersByPeriod(orders);
        final newOrdersCount = orders
            .where(
              (o) =>
                  o.orderStatus == OrderStatus.pending ||
                  o.orderStatus == OrderStatus.waitingConfirmation ||
                  o.orderStatus == OrderStatus.needsProcessing,
            )
            .length;
        final paidRevenue = periodOrders
            .where(
              (o) =>
                  o.paymentStatus == PaymentStatus.paid &&
                  o.orderStatus != OrderStatus.cancelled,
            )
            .fold<int>(0, (sum, o) => sum + o.total);
        final pendingRevenue = periodOrders
            .where(
              (o) =>
                  o.paymentStatus == PaymentStatus.pending &&
                  o.orderStatus != OrderStatus.cancelled,
            )
            .fold<int>(0, (sum, o) => sum + o.total);

        final pendingPrescriptions = consultService.pendingPrescriptionCount;
        final activeChats = consultService.activeThreadCount;
        final criticalStock = medService.criticalStockMedicines.length;
        final outOfStock = medService.outOfStockMedicines.length;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: const Text('Dashboard Apoteker'),
            actions: [
              const NotificationBellIcon(),
              IconButton(
                tooltip: 'Sinkronkan Data',
                onPressed: () {
                  orderService.initFirestoreSync();
                  medService.initFirestoreSync();
                  consultService.initFirestoreSync();
                  AppFeedback.showInfo(
                    context,
                    'Data disinkronkan dari server.',
                  );
                },
                icon: const Icon(AppIcons.refresh_rounded),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Card Apoteker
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.textPrimary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'TENAGA KEFARMASIAN',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Selamat Bertugas,\n${user?.name ?? "Apoteker"}',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Pastikan validasi resep, konsultasi pasien, dan penyiapan obat berjalan tepat dosis.',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Grid KPI
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.55,
                  children: [
                    _StatCard(
                      label: 'Resep Menunggu',
                      value: '$pendingPrescriptions',
                      icon: AppIcons.assignment_late_rounded,
                      color: AppColors.warning,
                      onTap: () => widget.onSwitchTab(1, subTab: 0),
                    ),
                    _StatCard(
                      label: 'Chat Konsultasi',
                      value: '$activeChats Aktif',
                      icon: AppIcons.forum_rounded,
                      color: AppColors.cyan,
                      onTap: () => widget.onSwitchTab(1, subTab: 1),
                    ),
                    _StatCard(
                      label: 'Pesanan Baru',
                      value: '$newOrdersCount Pesanan',
                      icon: AppIcons.medication_liquid_rounded,
                      color: AppColors.green,
                      onTap: () => widget.onSwitchTab(2, subTab: 0),
                    ),
                    _StatCard(
                      label: 'Kritis / Habis',
                      value: '$criticalStock / $outOfStock Obat',
                      icon: AppIcons.warning_amber_rounded,
                      color: AppColors.error,
                      onTap: () => widget.onSwitchTab(2, subTab: 1),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Ringkasan Keuangan Apotek dengan Filter Periode
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            AppIcons.account_balance_wallet_rounded,
                            color: AppColors.green,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Laporan Keuangan Apotek',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final entry in {
                            _FinancePeriod.daily: 'Harian',
                            _FinancePeriod.weekly: 'Mingguan',
                            _FinancePeriod.monthly: 'Bulanan',
                            _FinancePeriod.all: 'Semua',
                          }.entries)
                            ChoiceChip(
                              label: Text(
                                entry.value,
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: _period == entry.key,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) =>
                                  setState(() => _period = entry.key),
                            ),
                        ],
                      ),
                      const Divider(height: 20, color: AppColors.border),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Pendapatan Lunas',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  formatRupiah(paidRevenue),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Menunggu Bayar',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  formatRupiah(pendingRevenue),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.warning,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Transaksi',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${periodOrders.length}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.cyan,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (periodOrders.isNotEmpty) ...[
                        const Divider(height: 20, color: AppColors.border),
                        ...periodOrders.take(3).map(
                          (o) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${o.id} (${o.paymentStatus.label})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatRupiah(o.total),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Antrean Resep Terbaru
                const Text(
                  'Antrean Validasi Resep Terbaru',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                if (consultService.prescriptions.isEmpty)
                  const Text(
                    'Belum ada resep masuk.',
                    style: TextStyle(color: AppColors.textSecondary),
                  )
                else
                  ...consultService.prescriptions
                      .take(3)
                      .map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: AppColors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              title: Text(
                                '${p.userName} • ${p.doctorName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                p.notes,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                p.status.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: p.status.color,
                                ),
                              ),
                              onTap: () => widget.onSwitchTab(1, subTab: 0),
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

// ─── Tab 2: Validasi Resep & Chat Konsultasi Pasien ──────────────────────────
class _ApotekerResepChatTab extends StatefulWidget {
  final int initialSubTab;
  const _ApotekerResepChatTab({this.initialSubTab = 0});

  @override
  State<_ApotekerResepChatTab> createState() => _ApotekerResepChatTabState();
}

class _ApotekerResepChatTabState extends State<_ApotekerResepChatTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialSubTab,
    );
  }

  @override
  void didUpdateWidget(covariant _ApotekerResepChatTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab &&
        _tabController.index != widget.initialSubTab) {
      _tabController.animateTo(widget.initialSubTab);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showValidateModal(BuildContext context, PrescriptionRequest req) {
    const defaultApprovalNote = 'Konsumsi sesuai dosis tertera sesudah makan.';
    final noteCtrl = TextEditingController(
      text: req.pharmacistNote.isNotEmpty
          ? req.pharmacistNote
          : defaultApprovalNote,
    );
    final itemsSummaryCtrl = TextEditingController(
      text: req.prescriptionItemsSummary ?? '',
    );
    final totalPriceCtrl = TextEditingController(
      text: req.customTotalPrice != null ? '${req.customTotalPrice}' : '',
    );
    String? errorMsg;
    final selectedMeds = Set<String>.from(req.approvedMedicineIds);
    final allMeds = MedicineService().medicinesList;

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
              maxHeight: MediaQuery.of(modalCtx).size.height * 0.85,
            ),
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Validasi Resep ${req.id}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pasien: ${req.userName}\nDokter: ${req.doctorName} (${req.clinicName})',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Isi Resep / Keluhan:\n${req.notes}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  if (req.hasImage) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Foto Resep Dokter (ketuk untuk memperbesar):',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    PrescriptionImagePreview(
                      imageUrl: req.imageUrl,
                      imageBase64: req.imageBase64,
                      height: 170,
                      title: 'Resep ${req.id}',
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'Konfirmasi Obat yang Disetujui:',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: allMeds.map((Medicine m) {
                      final active = selectedMeds.contains(m.id);
                      return FilterChip(
                        label: Text(
                          '${m.name} (Stok: ${m.stock})',
                          style: TextStyle(
                            fontSize: 11,
                            color: active
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                        selected: active,
                        selectedColor: AppColors.cyan,
                        checkmarkColor: Colors.white,
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedMeds.add(m.id);
                            } else {
                              selectedMeds.remove(m.id);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: itemsSummaryCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Rincian Obat & Dosis (Opsional)',
                      hintText: 'Contoh: Paracetamol 500mg 3x1, Amoxicillin 3x1',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: totalPriceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Harga Resep (Rp, Opsional)',
                      hintText: 'Kosongkan jika mengikuti harga katalog',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Catatan / Aturan Pakai / Alasan Penolakan',
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorMsg!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          onPressed: () async {
                            final reason = noteCtrl.text.trim();
                            if (reason.isEmpty || reason == defaultApprovalNote) {
                              setModalState(() {
                                errorMsg =
                                    'Alasan penolakan wajib diisi secara spesifik.';
                              });
                              return;
                            }
                            final pharmacist =
                                AuthService().currentUser?.name ?? 'Apoteker';
                            await ConsultationService().validatePrescription(
                              id: req.id,
                              status: PrescriptionStatus.rejected,
                              approvedMedicineIds: selectedMeds.toList(),
                              pharmacistNote: reason,
                              pharmacistName: pharmacist,
                            );
                            if (!modalCtx.mounted) return;
                            Navigator.of(modalCtx).pop();
                            if (!context.mounted) return;
                            AppFeedback.showInfo(
                              context,
                              'Resep ${req.id} ditolak.',
                            );
                          },
                          child: const Text('Tolak Resep'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.brandGreen,
                            foregroundColor: AppColors.textPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          onPressed: () async {
                            final pharmacist =
                                AuthService().currentUser?.name ?? 'Apoteker';
                            final cleanedPrice = totalPriceCtrl.text
                                .replaceAll(RegExp(r'[^0-9]'), '');
                            final parsedPrice = cleanedPrice.isEmpty
                                ? null
                                : int.tryParse(cleanedPrice);
                            await ConsultationService().validatePrescription(
                              id: req.id,
                              status: PrescriptionStatus.approved,
                              approvedMedicineIds: selectedMeds.toList(),
                              pharmacistNote: noteCtrl.text,
                              pharmacistName: pharmacist,
                              customTotalPrice: parsedPrice,
                              prescriptionItemsSummary: itemsSummaryCtrl.text,
                            );
                            if (!modalCtx.mounted) return;
                            Navigator.of(modalCtx).pop();
                            if (!context.mounted) return;
                            AppFeedback.showSuccess(
                              context,
                              'Resep ${req.id} disetujui! Pasien kini dapat memesan obat.',
                            );
                          },
                          child: const Text('Setujui Resep'),
                        ),
                      ),
                    ],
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
    final consultService = ConsultationService();
    final medService = MedicineService();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Validasi Resep & Konsultasi'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.cyan,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.cyan,
          tabs: const [
            Tab(text: 'Validasi Resep'),
            Tab(text: 'Chat Pasien'),
          ],
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([consultService, medService]),
        builder: (context, _) {
          return TabBarView(
            controller: _tabController,
            children: [
                // Tab Validasi Resep
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: consultService.prescriptions.length,
                  itemBuilder: (context, index) {
                    final req = consultService.prescriptions[index];
                    final medNames = req.approvedMedicineIds
                        .map(
                          (id) =>
                              medService.getMedicineByIdSync(id)?.name ?? id,
                        )
                        .join(', ');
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
                                  '${req.id} • ${req.userName}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Text(
                                req.status.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: req.status.color,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${req.doctorName} (${req.clinicName})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            req.notes,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          if (req.hasImage) ...[
                            const SizedBox(height: 10),
                            PrescriptionImagePreview(
                              imageUrl: req.imageUrl,
                              imageBase64: req.imageBase64,
                              height: 120,
                              title: 'Resep ${req.id}',
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            'Obat: $medNames',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.cyan,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.cyan,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _showValidateModal(context, req),
                              icon: const Icon(
                                AppIcons.verified_outlined,
                                size: 18,
                              ),
                              label: Text(
                                req.status == PrescriptionStatus.pending
                                    ? 'Periksa & Validasi Resep'
                                    : 'Ubah Hasil Validasi',
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                // Tab Chat Pasien
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: consultService.threads.length,
                  itemBuilder: (context, index) {
                    final t = consultService.threads[index];
                    final last = t.lastMessage;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.green.withValues(
                              alpha: 0.12,
                            ),
                            child: const Icon(
                              AppIcons.person_rounded,
                              color: AppColors.green,
                            ),
                          ),
                          title: Text(
                            '${t.userName} — ${t.topic}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Builder(
                            builder: (_) {
                              final patient =
                                  AuthService().getUserByIdSync(t.userId);
                              final allergyInfo = (patient != null &&
                                      patient.allergies.isNotEmpty)
                                  ? 'Alergi: ${patient.allergies.join(', ')} • '
                                  : '';
                              return Text(
                                '$allergyInfo${last?.text ?? ''}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              );
                            },
                          ),
                          trailing: Icon(
                            t.isResolved
                                ? AppIcons.check_circle_rounded
                                : AppIcons.mark_chat_unread_rounded,
                            color: t.isResolved
                                ? AppColors.green
                                : AppColors.cyan,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ConsultationChatScreen(
                                  threadId: t.id,
                                  senderRole: 'apoteker',
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

// ─── Tab 3: Manajemen Pesanan Masuk & Stok Obat ──────────────────────────────
class _ApotekerOrdersStockTab extends StatefulWidget {
  final int initialSubTab;
  const _ApotekerOrdersStockTab({this.initialSubTab = 0});

  @override
  State<_ApotekerOrdersStockTab> createState() =>
      _ApotekerOrdersStockTabState();
}

class _ApotekerOrdersStockTabState extends State<_ApotekerOrdersStockTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String _orderFilter = 'Semua';
  String _stockQuery = '';
  StockFilterOption _stockFilter = StockFilterOption.all;

  static const List<String> _orderFilters = [
    'Semua',
    'Menunggu Konfirmasi',
    'Perlu Diproses',
    'Sedang Diproses',
    'Dikirim / Siap',
    'Selesai',
    'Masalah / Batal',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialSubTab,
    );
  }

  @override
  void didUpdateWidget(covariant _ApotekerOrdersStockTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab &&
        _tabController.index != widget.initialSubTab) {
      _tabController.animateTo(widget.initialSubTab);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<Order> _filterOrders(List<Order> orders) {
    switch (_orderFilter) {
      case 'Menunggu Konfirmasi':
        return orders
            .where(
              (o) =>
                  o.orderStatus == OrderStatus.waitingConfirmation ||
                  o.orderStatus == OrderStatus.pending,
            )
            .toList();
      case 'Perlu Diproses':
        return orders
            .where((o) => o.orderStatus == OrderStatus.needsProcessing)
            .toList();
      case 'Sedang Diproses':
        return orders
            .where((o) => o.orderStatus == OrderStatus.processing)
            .toList();
      case 'Dikirim / Siap':
        return orders
            .where(
              (o) =>
                  o.orderStatus == OrderStatus.ready ||
                  o.orderStatus == OrderStatus.shipping,
            )
            .toList();
      case 'Selesai':
        return orders
            .where((o) => o.orderStatus == OrderStatus.completed)
            .toList();
      case 'Masalah / Batal':
        return orders
            .where(
              (o) =>
                  o.orderStatus == OrderStatus.reported ||
                  o.orderStatus == OrderStatus.cancelled ||
                  o.problemReport != null,
            )
            .toList();
      default:
        return orders;
    }
  }

  Future<void> _showManualStockDialog(BuildContext context, Medicine m) async {
    final ctrl = TextEditingController(text: '${m.stock}');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Atur Stok ${m.name}'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Jumlah Stok Baru'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = int.tryParse(ctrl.text.trim());
              if (val == null || val < 0) {
                AppFeedback.showError(
                  context,
                  'Masukkan jumlah stok berupa angka valid (minimal 0).',
                );
                return;
              }
              Navigator.pop(ctx);
              MedicineService().updateStock(m.id, val);
              AppFeedback.showSuccess(
                context,
                'Stok ${m.name} diperbarui menjadi $val.',
              );
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderService();
    final medService = MedicineService();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Pesanan & Stok Obat'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.cyan,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.cyan,
          tabs: const [
            Tab(text: 'Penyiapan Pesanan'),
            Tab(text: 'Stok Obat'),
          ],
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([orderService, medService]),
        builder: (context, _) {
          final orders = _filterOrders(orderService.orders);
          final meds = medService.searchAndFilter(
            source: medService.medicinesList,
            query: _stockQuery,
            category: MedicineCategory.all,
            stockFilter: _stockFilter,
          );

          return TabBarView(
            controller: _tabController,
            children: [
              // Sub-tab Pesanan
              Column(
                children: [
                  SizedBox(
                    height: 46,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      scrollDirection: Axis.horizontal,
                      itemCount: _orderFilters.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (context, i) {
                        final f = _orderFilters[i];
                        return ChoiceChip(
                          label: Text(f, style: const TextStyle(fontSize: 11.5)),
                          selected: _orderFilter == f,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _orderFilter = f),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: orders.isEmpty
                        ? const Center(
                            child: Text(
                              'Tidak ada pesanan pada filter ini.',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          )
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
                                            o.id,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: o.orderStatus.color
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            o.orderStatus.label,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: o.orderStatus.color,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ...o.items.map(
                                      (it) => Text(
                                        '• ${it.medicineName} (${it.quantity}x ${it.unit})',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${o.pickupMethod.label} • ${o.paymentMethod.label} • ${o.paymentStatus.label} (${formatRupiah(o.total)})',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    if (o.paymentProofBase64 != null &&
                                        o.paymentProofBase64!.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      const Text(
                                        'Bukti Pembayaran Pelanggan:',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.cyan,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      PrescriptionImagePreview(
                                        imageBase64: o.paymentProofBase64,
                                        height: 120,
                                        title: 'Bukti Bayar ${o.id}',
                                      ),
                                    ],
                                    if (o.problemReport != null) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AppColors.error
                                              .withValues(alpha: 0.08),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          'Laporan (${o.problemReport!.status}): ${o.problemReport!.category} — ${o.problemReport!.description}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        if (o.orderStatus ==
                                                OrderStatus.pending ||
                                            o.orderStatus ==
                                                OrderStatus.waitingConfirmation)
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.cyan,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: () {
                                              orderService.updatePaymentStatus(
                                                o.id,
                                                PaymentStatus.paid,
                                              );
                                              AppFeedback.showSuccess(
                                                context,
                                                'Pembayaran diverifikasi, pesanan siap diproses.',
                                              );
                                            },
                                            child: const Text(
                                              'Verifikasi & Proses',
                                            ),
                                          ),
                                        if (o.orderStatus ==
                                            OrderStatus.needsProcessing)
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.cyan,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: () {
                                              orderService.updateOrderStatus(
                                                o.id,
                                                OrderStatus.processing,
                                              );
                                            },
                                            child: const Text(
                                              'Mulai Racik/Siapkan',
                                            ),
                                          ),
                                        if (o.orderStatus ==
                                            OrderStatus.processing)
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.brandGreen,
                                              foregroundColor:
                                                  AppColors.textPrimary,
                                            ),
                                            onPressed: () {
                                              final next = o.pickupMethod ==
                                                      PickupMethod.pickup
                                                  ? OrderStatus.ready
                                                  : OrderStatus.shipping;
                                              orderService.updateOrderStatus(
                                                o.id,
                                                next,
                                              );
                                            },
                                            child: Text(
                                              o.pickupMethod ==
                                                      PickupMethod.pickup
                                                  ? 'Tandai Siap Diambil'
                                                  : 'Serahkan ke Kurir',
                                            ),
                                          ),
                                        if (o.orderStatus ==
                                                OrderStatus.ready ||
                                            o.orderStatus ==
                                                OrderStatus.shipping)
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.green,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: () {
                                              orderService.confirmReceived(o.id);
                                            },
                                            child: const Text('Selesaikan'),
                                          ),
                                        if (o.problemReport != null &&
                                            o.problemReport!.status !=
                                                'Selesai Ditangani')
                                          OutlinedButton(
                                            onPressed: () {
                                              orderService
                                                  .resolveProblemReport(o.id);
                                            },
                                            child: const Text(
                                              'Tandai Masalah Selesai',
                                            ),
                                          ),
                                        if (o.orderStatus !=
                                                OrderStatus.completed &&
                                            o.orderStatus !=
                                                OrderStatus.cancelled)
                                          OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppColors.error,
                                            ),
                                            onPressed: () {
                                              orderService.cancelOrder(o.id);
                                            },
                                            child: const Text('Batalkan'),
                                          ),
                                      ],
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
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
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

              // Sub-tab Stok Obat
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: TextField(
                      onChanged: (v) => setState(() => _stockQuery = v),
                      decoration: const InputDecoration(
                        hintText: 'Cari nama obat...',
                        prefixIcon: Icon(AppIcons.search_rounded),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: StockFilterOption.values.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (context, i) {
                        final opt = StockFilterOption.values[i];
                        return ChoiceChip(
                          label: Text(
                            opt.label,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: _stockFilter == opt,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _stockFilter = opt),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: meds.length,
                      itemBuilder: (context, index) {
                        final m = meds[index];
                        final isLow = m.stock <= 20;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isLow ? AppColors.error : AppColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      '${m.category} • ${m.formattedPrice}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'Stok: ${m.stock}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color:
                                      isLow ? AppColors.error : AppColors.green,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Atur Stok Manual',
                                onPressed: () =>
                                    _showManualStockDialog(context, m),
                                icon: const Icon(
                                  AppIcons.edit_outlined,
                                  color: AppColors.cyan,
                                  size: 20,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Tambah 10 Stok',
                                onPressed: () {
                                  medService.updateStock(m.id, m.stock + 10);
                                  AppFeedback.showSuccess(
                                    context,
                                    'Stok ${m.name} ditambah +10.',
                                  );
                                },
                                icon: const Icon(
                                  AppIcons.add_circle_outline_rounded,
                                  color: AppColors.green,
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
            ],
          );
        },
      ),
    );
  }
}

// ─── Tab 4: Profil Apoteker ──────────────────────────────────────────────────
class _ApotekerProfileTab extends StatelessWidget {
  const _ApotekerProfileTab();

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Profil Apoteker'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: AppColors.cyan.withValues(alpha: 0.15),
              child: const Icon(
                AppIcons.medical_services_rounded,
                size: 44,
                color: AppColors.cyan,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              user?.name ?? 'Apoteker',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              user?.email ?? '',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.cyan.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Role: Apoteker',
                style: TextStyle(
                  color: AppColors.cyan,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 28),
            ListTile(
              tileColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(
                AppIcons.person_outline_rounded,
                color: AppColors.cyan,
              ),
              title: const Text('Edit Profil Apoteker'),
              trailing: const Icon(AppIcons.arrow_forward_ios, size: 14),
              onTap: () => _showEditProfileModal(context),
            ),
            const SizedBox(height: 12),
            ListTile(
              tileColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(AppIcons.lock_outline, color: AppColors.cyan),
              title: const Text('Ubah Password'),
              trailing: const Icon(AppIcons.arrow_forward_ios, size: 14),
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRoutes.changePassword),
            ),
            const SizedBox(height: 12),
            ListTile(
              tileColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(
                AppIcons.logout_rounded,
                color: AppColors.error,
              ),
              title: const Text(
                'Keluar Akun',
                style: TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onTap: () => showLogoutConfirmDialog(context),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditProfileModal(BuildContext context) {
    final user = AuthService().currentUser;
    if (user == null) return;
    final nameCtrl = TextEditingController(text: user.name);
    final phoneCtrl = TextEditingController(text: user.phone);
    final addrCtrl = TextEditingController(text: user.address);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Edit Profil Apoteker',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Lengkap'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Nomor Telepon'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: addrCtrl,
              decoration: const InputDecoration(labelText: 'Alamat'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await AuthService().updateCurrentUserProfile(
                  name: nameCtrl.text,
                  phone: phoneCtrl.text,
                  address: addrCtrl.text,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.cyan,
                foregroundColor: Colors.white,
              ),
              child: const Text('Simpan Perubahan'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _StatCard({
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
