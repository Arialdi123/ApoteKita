import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../app/routes.dart';
import '../../services/article_service.dart';
import '../../services/auth_service.dart';
import '../../services/medicine_service.dart';
import '../../models/medicine.dart';
import '../../widgets/catalog_widgets.dart';
import '../../widgets/order_widgets.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/auth_widgets.dart';
import '../../widgets/notification_bell_icon.dart';
import 'catalog_screen.dart';
import 'orders_screen.dart';
import 'consultation_tab.dart';

// ─── Home User Screen (dengan Bottom Navigation) ──────────────────────────────
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  // Halaman-halaman bottom nav
  // Catatan: CatalogScreen tidak dapat const karena stateful
  final List<Widget> _pages = [
    const _BerandaTab(),
    const CatalogScreen(),
    const OrdersScreen(isTab: true),
    const UserConsultationTab(),
    const _ProfilTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() {
    const items = [
      CurvedFooterItem(
        icon: AppIcons.home_rounded,
        activeIcon: AppIcons.home_rounded,
        label: 'Beranda',
      ),
      CurvedFooterItem(
        icon: AppIcons.medical_services_rounded,
        activeIcon: AppIcons.medical_services_rounded,
        label: 'Katalog',
      ),
      CurvedFooterItem(
        icon: AppIcons.receipt_long_rounded,
        activeIcon: AppIcons.receipt_long_rounded,
        label: 'Pesanan',
      ),
      CurvedFooterItem(
        icon: AppIcons.support_agent_rounded,
        activeIcon: AppIcons.support_agent_rounded,
        label: 'Konsultasi',
      ),
      CurvedFooterItem(
        icon: AppIcons.person_rounded,
        activeIcon: AppIcons.person_rounded,
        label: 'Profil',
      ),
    ];

    return CurvedFooterBar(
      selectedIndex: _selectedIndex,
      items: items,
      onTap: (i) => setState(() => _selectedIndex = i),
    );
  }
}

// ─── Tab Beranda ──────────────────────────────────────────────────────────────
class _BerandaTab extends StatefulWidget {
  const _BerandaTab();

  @override
  State<_BerandaTab> createState() => _BerandaTabState();
}

class _BerandaTabState extends State<_BerandaTab> {
  List<Medicine> _popularMeds = [];
  bool _loadingMeds = true;

  // Kategori shortcut di home menggunakan token warna brand.
  static const _quickCategories = [
    {
      'label': 'Vitamin',
      'icon': AppIcons.health_and_safety_rounded,
      'color': AppColors.green,
      'cat': 'Vitamin',
    },
    {
      'label': 'Obat Flu',
      'icon': AppIcons.medical_services_rounded,
      'color': AppColors.cyan,
      'cat': 'Obat Flu',
    },
    {
      'label': 'Obat Demam',
      'icon': AppIcons.thermostat_rounded,
      'color': AppColors.cyan,
      'cat': 'Obat Demam',
    },
    {
      'label': 'Suplemen',
      'icon': AppIcons.spa_rounded,
      'color': AppColors.green,
      'cat': 'Suplemen',
    },
    {
      'label': 'Obat Batuk',
      'icon': AppIcons.local_pharmacy_rounded,
      'color': AppColors.cyan,
      'cat': 'Obat Batuk',
    },
    {
      'label': 'Pencernaan',
      'icon': AppIcons.medication_rounded,
      'color': AppColors.green,
      'cat': 'Obat Pencernaan',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadPopular();
    MedicineService().addListener(_loadPopular);
  }

  @override
  void dispose() {
    MedicineService().removeListener(_loadPopular);
    super.dispose();
  }

  Future<void> _loadPopular() async {
    final meds = await MedicineService().getPopularMedicines(limit: 4);
    if (!mounted) return;
    setState(() {
      _popularMeds = meds;
      _loadingMeds = false;
    });
  }

  void _goToCatalogWithFilter(String category) {
    Navigator.of(context).pushNamed(AppRoutes.catalog, arguments: category);
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;
    final firstName = user?.name.split(' ').first ?? 'Pengguna';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          // ── App Bar ──────────────────────────────────────────────────────
          SliverAppBar(
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            floating: true,
            snap: true,
            title: RichText(
              text: const TextSpan(
                children: [
                  TextSpan(
                    text: 'Apote',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandGreen,
                    ),
                  ),
                  TextSpan(
                    text: 'Kita',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.cyan,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              const NotificationBellIcon(),
              const CartBadgeIcon(),
              const SizedBox(width: 8),
            ],
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),

                  // ── Sapaan ────────────────────────────────────────────────
                  Text(
                    'Halo, $firstName 👋',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Butuh obat hari ini?',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Search Bar (tap → Katalog) ─────────────────────────────
                  GestureDetector(
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.catalog),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            AppIcons.search_rounded,
                            color: AppColors.cyan,
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Cari obat, suplemen, atau produk kesehatan...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textHint,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Banner Promo ──────────────────────────────────────────
                  _buildBanner(),

                  const SizedBox(height: 16),

                  // ── Layanan Kesehatan Cepat ───────────────────────────────
                  _buildHealthShortcuts(context),

                  const SizedBox(height: 24),

                  // ── Kategori Cepat ────────────────────────────────────────
                  _buildSectionTitle(
                    'Kategori Obat',
                    onSeeAll: () =>
                        Navigator.of(context).pushNamed(AppRoutes.catalog),
                  ),
                  const SizedBox(height: 14),
                  _buildQuickCategories(),

                  const SizedBox(height: 28),

                  // ── Obat Populer ──────────────────────────────────────────
                  _buildSectionTitle(
                    'Obat Populer',
                    onSeeAll: () =>
                        Navigator.of(context).pushNamed(AppRoutes.catalog),
                  ),
                  const SizedBox(height: 14),
                  _buildPopularMeds(),

                  const SizedBox(height: 28),

                  // ── Edukasi ───────────────────────────────────────────────
                  _buildSectionTitle(
                    'Edukasi Obat',
                    onSeeAll: () =>
                        Navigator.of(context).pushNamed(AppRoutes.education),
                  ),
                  const SizedBox(height: 14),
                  _buildEducationSection(),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthShortcuts(BuildContext context) {
    final shortcuts = [
      (
        icon: AppIcons.alarm_rounded,
        label: 'Pengingat Obat',
        color: AppColors.cyan,
        route: AppRoutes.medicationReminder,
      ),
      (
        icon: AppIcons.smart_toy_outlined,
        label: 'Chatbot AI',
        color: AppColors.green,
        route: AppRoutes.chatbot,
      ),
      (
        icon: AppIcons.compare_arrows_rounded,
        label: 'Cek Interaksi',
        color: AppColors.warning,
        route: AppRoutes.drugInteraction,
      ),
    ];

    return Row(
      children: shortcuts.map((s) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Tactile3DButton(
              height: null,
              backgroundColor: AppColors.surface,
              lipColor: const Color(0xFFD5DCE4),
              borderColor: AppColors.border,
              borderWidth: 1.3,
              borderRadius: 16,
              lipDepth: 3.5,
              onPressed: () => Navigator.of(context).pushNamed(s.route),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 11,
                  horizontal: 6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: s.color.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(s.icon, color: s.color, size: 20),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.label,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildBanner() {
    return GestureDetector(
      onTap: () => Navigator.of(context).pushNamed(AppRoutes.catalog),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.green.withValues(alpha: 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Solusi Kesehatan\nAnda di Sini',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Temukan obat yang Anda butuhkan dengan mudah.',
                    style: TextStyle(
                      color: AppColors.textPrimary.withValues(alpha: 0.78),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Tactile3DButton(
                    width: null,
                    height: 38,
                    backgroundColor: Colors.white,
                    lipColor: const Color(0xFFD5DCE4),
                    borderColor: Colors.white,
                    borderWidth: 1.0,
                    borderRadius: 12,
                    lipDepth: 3.5,
                    onPressed: () =>
                        Navigator.of(context).pushNamed(AppRoutes.catalog),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        'Jelajahi Katalog →',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.textPrimary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                AppIcons.local_pharmacy_rounded,
                color: AppColors.textPrimary,
                size: 40,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, {VoidCallback? onSeeAll}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        if (onSeeAll != null) ...[
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onSeeAll,
            child: const Text(
              'Lihat Semua',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.cyan,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuickCategories() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 1.1,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: _quickCategories.length,
      itemBuilder: (context, i) {
        final cat = _quickCategories[i];
        final color = cat['color'] as Color;
        return Tactile3DButton(
          height: null,
          backgroundColor: AppColors.surface,
          lipColor: const Color(0xFFD5DCE4),
          borderColor: AppColors.border,
          borderWidth: 1.3,
          borderRadius: 16,
          lipDepth: 3.5,
          onPressed: () => _goToCatalogWithFilter(cat['cat'] as String),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(cat['icon'] as IconData, color: color, size: 24),
                ),
                const SizedBox(height: 6),
                Text(
                  cat['label'] as String,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPopularMeds() {
    if (_loadingMeds) {
      return const SizedBox(
        height: 160,
        child: Center(
          child: CircularProgressIndicator(
            color: AppColors.green,
            strokeWidth: 2,
          ),
        ),
      );
    }

    return SizedBox(
      height: 185,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _popularMeds.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final med = _popularMeds[i];
          return MedicineCard(
            medicine: med,
            compact: true,
            onTap: () => Navigator.of(
              context,
            ).pushNamed(AppRoutes.medicineDetail, arguments: med.id),
          );
        },
      ),
    );
  }

  Widget _buildEducationSection() {
    final articleService = ArticleService();

    return ListenableBuilder(
      listenable: articleService,
      builder: (context, _) {
        final articles = articleService.articles.take(3).toList();

        return Column(
          children: [
            SizedBox(
              height: 140,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: articles.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final art = articles[i];
                  return EducationCard(
                    id: art.id,
                    title: art.title,
                    category: art.category,
                    summary: art.summary,
                    datePublished: art.datePublished,
                    iconName: art.iconName,
                    compact: true,
                    onTap: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.articleDetail, arguments: art.id),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─── Tab Profil ───────────────────────────────────────────────────────────────
class _ProfilTab extends StatelessWidget {
  const _ProfilTab();

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();

    return ListenableBuilder(
      listenable: authService,
      builder: (context, _) {
        final user = authService.currentUser;
        final isGuest = authService.isGuestMode || user == null;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text(
              'Profil Saya',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              children: [
                // ── Avatar ─────────────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: AppColors.green,
                    shape: BoxShape.circle,
                  ),
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      shape: BoxShape.circle,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child:
                        (user?.photoUrl != null &&
                            user!.photoUrl!.startsWith('http'))
                        ? Image.network(
                            user.photoUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(
                              AppIcons.person_rounded,
                              size: 52,
                              color: AppColors.green,
                            ),
                          )
                        : const Icon(
                            AppIcons.person_rounded,
                            size: 52,
                            color: AppColors.green,
                          ),
                  ),
                ),

                const SizedBox(height: 14),

                Text(
                  isGuest ? 'Pengunjung (Mode Tamu)' : user.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isGuest
                      ? 'Masuk untuk mengakses riwayat pesanan & pengingat obat'
                      : user.email,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (!isGuest && user.phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    user.phone,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (!isGuest && user.address.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    user.address,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],

                const SizedBox(height: 24),

                // ── Menu Card ──────────────────────────────────────────────────
                _buildMenuCard(context, isGuest: isGuest),

                const SizedBox(height: 80),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMenuCard(BuildContext context, {required bool isGuest}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            if (!isGuest) ...[
              _buildMenuItem(
                icon: AppIcons.person_outline_rounded,
                label: 'Edit Profil & Alamat',
                onTap: () => _showEditProfileDialog(context),
              ),
              const Divider(height: 1, color: AppColors.border, indent: 56),
              _buildMenuItem(
                icon: AppIcons.alarm_rounded,
                label: 'Pengingat Jadwal Minum Obat',
                onTap: () => Navigator.of(
                  context,
                ).pushNamed(AppRoutes.medicationReminder),
              ),
              const Divider(height: 1, color: AppColors.border, indent: 56),
              _buildMenuItem(
                icon: AppIcons.warning_amber_rounded,
                label: 'Riwayat Alergi Obat',
                onTap: () => _showAllergiesDialog(context),
              ),
              const Divider(height: 1, color: AppColors.border, indent: 56),
            ],
            _buildMenuItem(
              icon: AppIcons.smart_toy_outlined,
              label: 'Asisten Virtual (Chatbot)',
              onTap: () => Navigator.of(context).pushNamed(AppRoutes.chatbot),
            ),
            const Divider(height: 1, color: AppColors.border, indent: 56),
            _buildMenuItem(
              icon: AppIcons.help_outline_rounded,
              label: 'Pusat Bantuan (FAQ)',
              onTap: () => _showFaqSheet(context),
            ),
            if (!isGuest) ...[
              const Divider(height: 1, color: AppColors.border, indent: 56),
              _buildMenuItem(
                icon: AppIcons.lock_outline,
                label: 'Keamanan Akun & Ubah Password',
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.changePassword),
              ),
              const Divider(height: 1, color: AppColors.border, indent: 56),
              _buildMenuItem(
                icon: AppIcons.logout_rounded,
                label: 'Keluar',
                color: AppColors.error,
                onTap: () => showLogoutConfirmDialog(context),
              ),
            ] else ...[
              const Divider(height: 1, color: AppColors.border, indent: 56),
              _buildMenuItem(
                icon: AppIcons.login_rounded,
                label: 'Masuk / Daftar Akun',
                color: AppColors.cyan,
                onTap: () => AuthService().exitGuestMode(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context) {
    final authService = AuthService();
    final user = authService.currentUser;
    if (user == null) return;

    final nameCtrl = TextEditingController(text: user.name);
    final phoneCtrl = TextEditingController(text: user.phone);
    final addressCtrl = TextEditingController(text: user.address);
    final photoCtrl = TextEditingController(text: user.photoUrl ?? '');

    showModalBottomSheet(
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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Edit Profil & Alamat',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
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
                controller: addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Alamat Pengiriman Utama',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: photoCtrl,
                decoration: const InputDecoration(
                  labelText: 'URL Foto Profil (Opsional)',
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  await authService.updateCurrentUserProfile(
                    name: nameCtrl.text,
                    phone: phoneCtrl.text,
                    address: addressCtrl.text,
                    photoUrl: photoCtrl.text.trim().isEmpty
                        ? null
                        : photoCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.cyan,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text(
                  'Simpan Perubahan',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAllergiesDialog(BuildContext context) {
    final authService = AuthService();
    final ctrl = TextEditingController(
      text: (authService.currentUser?.allergies ?? []).join(', '),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Riwayat Alergi Obat'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Pisahkan dengan koma',
            hintText: 'Contoh: Penisilin, Ibuprofen',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final items = ctrl.text
                  .split(',')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              await authService.updateCurrentUserAllergies(items);
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showFaqSheet(BuildContext context) {
    const faqs = [
      (
        'Bagaimana cara menebus obat dengan resep dokter?',
        'Buka tab Konsultasi → pilih Validasi Resep → Unggah Resep. Setelah disetujui Apoteker, klik "Pesan Obat Resep Sekarang".',
      ),
      (
        'Bagaimana cara melacak status pesanan saya?',
        'Buka tab Pesanan. Setiap perubahan dari Pegawai/Apoteker (Diproses, Siap Diambil, Dikirim, Selesai) akan diperbarui secara langsung.',
      ),
      (
        'Apakah saya bisa berkonsultasi gratis dengan Apoteker?',
        'Ya! Buka tab Konsultasi → Tanya Apoteker untuk memulai chat langsung dengan tenaga kefarmasian ApoteKita.',
      ),
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Text(
              'Pusat Bantuan (FAQ)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            ...faqs.map(
              (f) => ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  f.$1,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      f.$2,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    final itemColor = color ?? AppColors.textPrimary;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: itemColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: itemColor, size: 20),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: itemColor,
        ),
      ),
      trailing: Icon(
        AppIcons.arrow_forward_ios,
        size: 14,
        color: color != null ? itemColor : AppColors.textSecondary,
      ),
      onTap: onTap,
    );
  }
}
