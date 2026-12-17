import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../data/education_data.dart';
import '../../data/interaction_data.dart';
import '../../models/medicine.dart';
import '../../services/article_service.dart';
import '../../services/interaction_service.dart';
import '../../services/medicine_service.dart';
import '../../widgets/auth_widgets.dart';

/// Tab Khusus Admin untuk CRUD Artikel Edukasi (`articles`) dan Interaksi Obat (`drug_interactions`).
class AdminContentTab extends StatelessWidget {
  const AdminContentTab({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Manajemen Konten & Interaksi'),
          bottom: const TabBar(
            labelColor: AppColors.green,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.green,
            tabs: [
              Tab(
                icon: Icon(AppIcons.article_outlined, size: 18),
                text: 'Artikel Edukasi',
              ),
              Tab(
                icon: Icon(AppIcons.compare_arrows_rounded, size: 18),
                text: 'Interaksi Obat',
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_AdminArticlesPane(), _AdminInteractionsPane()],
        ),
      ),
    );
  }
}

class _AdminArticlesPane extends StatefulWidget {
  const _AdminArticlesPane();

  @override
  State<_AdminArticlesPane> createState() => _AdminArticlesPaneState();
}

class _AdminArticlesPaneState extends State<_AdminArticlesPane> {
  String _query = '';

  static const List<String> _categories = [
    'Panduan Obat',
    'Jenis Obat',
    'Keamanan Obat',
    'Interaksi Obat',
    'Edukasi Kesehatan',
  ];

  static const List<String> _iconOptions = [
    'medication',
    'local_pharmacy',
    'home',
    'health_and_safety',
    'warning',
    'biotech',
    'compare_arrows',
    'support_agent',
  ];

  void _openArticleForm(BuildContext context, {EducationArticle? existing}) {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final summaryCtrl = TextEditingController(text: existing?.summary ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final dateCtrl = TextEditingController(
      text: existing?.datePublished.isNotEmpty == true
          ? existing!.datePublished
          : '9 Desember 2026',
    );
    var selectedCategory =
        (existing != null && _categories.contains(existing.category))
        ? existing.category
        : _categories.first;
    var selectedIcon =
        (existing != null && _iconOptions.contains(existing.iconName))
        ? existing.iconName
        : _iconOptions.first;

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
                      existing == null
                          ? 'Tambah Artikel Edukasi'
                          : 'Edit Artikel Edukasi',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Judul Artikel',
                        hintText: 'Contoh: Cara Aman Minum Antibiotik',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategory,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Kategori'),
                      items: _categories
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
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: dateCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Tanggal Terbit',
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Wajib diisi'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedIcon,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Ikon',
                            ),
                            items: _iconOptions
                                .map(
                                  (ic) => DropdownMenuItem(
                                    value: ic,
                                    child: Text(
                                      ic,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedIcon = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: summaryCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Ringkasan Singkat',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: contentCtrl,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        labelText: 'Isi Artikel',
                        alignLabelWithHint: true,
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final service = ArticleService();
                        final article = EducationArticle(
                          id: existing?.id ?? '',
                          title: titleCtrl.text.trim(),
                          category: selectedCategory,
                          summary: summaryCtrl.text.trim(),
                          content: contentCtrl.text.trim(),
                          datePublished: dateCtrl.text.trim(),
                          iconName: selectedIcon,
                        );
                        if (existing == null) {
                          await service.addArticle(article);
                        } else {
                          await service.updateArticle(article);
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          AppFeedback.showSuccess(
                            context,
                            existing == null
                                ? 'Artikel baru berhasil ditambahkan.'
                                : 'Artikel berhasil diperbarui.',
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandGreen,
                        foregroundColor: AppColors.textPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        existing == null
                            ? 'Simpan Artikel'
                            : 'Perbarui Artikel',
                        style: const TextStyle(fontWeight: FontWeight.w700),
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

  void _confirmDelete(BuildContext context, EducationArticle article) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Artikel?'),
        content: Text('Artikel "${article.title}" akan dihapus dari database.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              await ArticleService().deleteArticle(article.id);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                AppFeedback.showInfo(
                  context,
                  'Artikel "${article.title}" dihapus.',
                );
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = ArticleService();

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final filtered = service.searchArticles(_query);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        hintText: 'Cari artikel edukasi...',
                        prefixIcon: Icon(AppIcons.search_rounded),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: () => _openArticleForm(context),
                    icon: const Icon(AppIcons.add_rounded, size: 18),
                    label: const Text('Tambah'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandGreen,
                      foregroundColor: AppColors.textPrimary,
                      minimumSize: const Size(0, 46),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('Belum ada artikel edukasi.'))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final art = filtered[index];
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
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppColors.green.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  AppIcons.article_rounded,
                                  color: AppColors.green,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      art.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${art.category} • ${art.datePublished}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit Artikel',
                                onPressed: () =>
                                    _openArticleForm(context, existing: art),
                                icon: const Icon(
                                  AppIcons.edit_outlined,
                                  color: AppColors.cyan,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hapus Artikel',
                                onPressed: () => _confirmDelete(context, art),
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
        );
      },
    );
  }
}

class _AdminInteractionsPane extends StatelessWidget {
  const _AdminInteractionsPane();

  Color _levelColor(InteractionLevel level) {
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

  void _openInteractionForm(BuildContext context, {DrugInteraction? existing}) {
    final medService = MedicineService();
    final medicines = medService.medicinesList;
    if (medicines.length < 2) {
      AppFeedback.showError(
        context,
        'Minimal dibutuhkan 2 data obat untuk membuat aturan interaksi.',
      );
      return;
    }

    String med1Id =
        existing != null && medicines.any((m) => m.id == existing.medicine1Id)
        ? existing.medicine1Id
        : medicines.first.id;
    String med2Id =
        existing != null && medicines.any((m) => m.id == existing.medicine2Id)
        ? existing.medicine2Id
        : medicines[1].id;
    var level = existing?.level ?? InteractionLevel.caution;

    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final recCtrl = TextEditingController(text: existing?.recommendation ?? '');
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
                      existing == null
                          ? 'Tambah Interaksi Obat'
                          : 'Edit Interaksi Obat',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: med1Id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Obat Pertama',
                      ),
                      items: medicines
                          .map(
                            (m) => DropdownMenuItem(
                              value: m.id,
                              child: Text(
                                m.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => med1Id = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: med2Id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Obat Kedua',
                      ),
                      items: medicines
                          .map(
                            (m) => DropdownMenuItem(
                              value: m.id,
                              child: Text(
                                m.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      validator: (v) =>
                          v == med1Id ? 'Pilih dua obat yang berbeda' : null,
                      onChanged: (v) {
                        if (v != null) setModalState(() => med2Id = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<InteractionLevel>(
                      initialValue: level,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Tingkat Interaksi',
                      ),
                      items: InteractionLevel.values
                          .map(
                            (lv) => DropdownMenuItem(
                              value: lv,
                              child: Text(
                                lv.displayTitle,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => level = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi Interaksi',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: recCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Rekomendasi / Saran',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final service = InteractionService();
                        final payload = DrugInteraction(
                          id: existing?.resolvedId ?? '',
                          medicine1Id: med1Id,
                          medicine2Id: med2Id,
                          level: level,
                          description: descCtrl.text.trim(),
                          recommendation: recCtrl.text.trim(),
                        );
                        if (existing == null) {
                          await service.addInteraction(payload);
                        } else {
                          await service.updateInteraction(payload);
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          AppFeedback.showSuccess(
                            context,
                            existing == null
                                ? 'Data interaksi obat berhasil ditambahkan.'
                                : 'Data interaksi obat berhasil diperbarui.',
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandGreen,
                        foregroundColor: AppColors.textPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        existing == null
                            ? 'Simpan Interaksi'
                            : 'Perbarui Interaksi',
                        style: const TextStyle(fontWeight: FontWeight.w700),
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

  void _confirmDelete(
    BuildContext context,
    DrugInteraction item,
    String pairLabel,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Interaksi Obat?'),
        content: Text('Aturan interaksi "$pairLabel" akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              await InteractionService().deleteInteraction(item.resolvedId);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                AppFeedback.showInfo(
                  context,
                  'Aturan interaksi "$pairLabel" dihapus.',
                );
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = InteractionService();
    final medService = MedicineService();

    return ListenableBuilder(
      listenable: Listenable.merge([service, medService]),
      builder: (context, _) {
        final items = service.interactions;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${items.length} aturan interaksi terdaftar',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openInteractionForm(context),
                    icon: const Icon(AppIcons.add_rounded, size: 18),
                    label: const Text('Tambah'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandGreen,
                      foregroundColor: AppColors.textPrimary,
                      minimumSize: const Size(0, 42),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(child: Text('Belum ada data interaksi obat.'))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final Medicine? m1 = medService.getMedicineByIdSync(
                          item.medicine1Id,
                        );
                        final Medicine? m2 = medService.getMedicineByIdSync(
                          item.medicine2Id,
                        );
                        final name1 = m1?.name ?? item.medicine1Id;
                        final name2 = m2?.name ?? item.medicine2Id;
                        final pairLabel = '$name1 ↔ $name2';
                        final color = _levelColor(item.level);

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
                                  Expanded(
                                    child: Text(
                                      pairLabel,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.level.severityLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Edit Interaksi',
                                    onPressed: () => _openInteractionForm(
                                      context,
                                      existing: item,
                                    ),
                                    icon: const Icon(
                                      AppIcons.edit_outlined,
                                      color: AppColors.cyan,
                                      size: 20,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Hapus Interaksi',
                                    onPressed: () => _confirmDelete(
                                      context,
                                      item,
                                      pairLabel,
                                    ),
                                    icon: const Icon(
                                      AppIcons.delete_outline_rounded,
                                      color: AppColors.error,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                              if (item.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  item.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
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
