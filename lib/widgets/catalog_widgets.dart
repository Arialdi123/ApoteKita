import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/medicine.dart';
import 'app_widgets.dart';

// ─── Medicine Image (Reusable) ────────────────────────────────────────────────
/// Menampilkan gambar obat (asset lokal `assets/...` atau URL jaringan)
/// dengan fallback otomatis ke ikon Material jika kosong atau gagal dimuat.
class MedicineImage extends StatelessWidget {
  final Medicine medicine;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double iconSize;
  final Color? backgroundColor;
  final Color? iconColor;
  final BorderRadius? borderRadius;

  const MedicineImage({
    super.key,
    required this.medicine,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.iconSize = 44,
    this.backgroundColor,
    this.iconColor,
    this.borderRadius,
  });

  Widget _buildFallback() {
    return Container(
      width: width,
      height: height,
      color: backgroundColor ?? AppColors.green.withValues(alpha: 0.08),
      alignment: Alignment.center,
      child: Icon(
        MedicineCard._resolveIcon(medicine.imageIcon),
        size: iconSize,
        color: iconColor ?? AppColors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final source = medicine.resolvedImageUrl;
    final bg = backgroundColor ?? const Color(0xFFF3FBF8);

    Widget content;
    if (source.isEmpty) {
      content = _buildFallback();
    } else if (source.startsWith('http://') || source.startsWith('https://')) {
      content = Container(
        width: width,
        height: height,
        color: bg,
        child: Image.network(
          source,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => _buildFallback(),
        ),
      );
    } else {
      content = Container(
        width: width,
        height: height,
        color: bg,
        child: Image.asset(
          source,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => _buildFallback(),
        ),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }
}

// ─── Medicine Card ─────────────────────────────────────────────────────────────
/// Card obat untuk grid/list di halaman katalog dan home.
class MedicineCard extends StatelessWidget {
  final Medicine medicine;
  final VoidCallback? onTap;
  final bool compact; // versi ringkas untuk home

  const MedicineCard({
    super.key,
    required this.medicine,
    this.onTap,
    this.compact = false,
  });

  // Mapping icon name ke IconData
  static IconData _resolveIcon(String name) {
    const map = {
      'medication': AppIcons.medication_rounded,
      'medication_liquid': AppIcons.medication_liquid_rounded,
      'local_pharmacy': AppIcons.local_pharmacy_rounded,
      'medical_services': AppIcons.medical_services_rounded,
      'health_and_safety': AppIcons.health_and_safety_rounded,
      'spa': AppIcons.spa_rounded,
      'child_care': AppIcons.child_care_rounded,
      'biotech': AppIcons.biotech_rounded,
    };
    return map[name] ?? AppIcons.medication_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return compact ? _buildCompact(context) : _buildFull(context);
  }

  // Versi lengkap untuk grid katalog
  Widget _buildFull(BuildContext context) {
    return Tactile3DButton(
      onPressed: onTap,
      height: double.infinity,
      width: double.infinity,
      backgroundColor: AppColors.surface,
      lipColor: const Color(0xFFD5DCE4),
      borderColor: AppColors.border,
      borderWidth: 1.3,
      borderRadius: 16,
      lipDepth: 3.5,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gambar/icon area
            MedicineImage(
              medicine: medicine,
              width: double.infinity,
              height: 92,
              fit: BoxFit.contain,
              iconSize: 46,
              backgroundColor: medicine.resolvedImageUrl.isNotEmpty
                  ? const Color(0xFFF3FBF8)
                  : AppColors.green.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14.5),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Kategori badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cyan.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      medicine.category,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: AppColors.cyan,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  const SizedBox(height: 5),

                  // Nama obat
                  Text(
                    medicine.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 6),

                  // Harga
                  Text(
                    medicine.formattedPrice,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.green,
                    ),
                  ),

                  const SizedBox(height: 4),

                  // Status stok
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: medicine.isAvailable
                              ? AppColors.green
                              : AppColors.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        medicine.isAvailable ? 'Tersedia' : 'Stok Habis',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: medicine.isAvailable
                              ? AppColors.green
                              : AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Versi ringkas (horizontal) untuk home
  Widget _buildCompact(BuildContext context) {
    return Tactile3DButton(
      onPressed: onTap,
      width: 160,
      height: null,
      backgroundColor: AppColors.surface,
      lipColor: const Color(0xFFD5DCE4),
      borderColor: AppColors.border,
      borderWidth: 1.3,
      borderRadius: 16,
      lipDepth: 3.5,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail gambar / icon
              MedicineImage(
                medicine: medicine,
                width: 54,
                height: 54,
                fit: BoxFit.cover,
                iconSize: 28,
                backgroundColor: medicine.resolvedImageUrl.isNotEmpty
                    ? const Color(0xFFF3FBF8)
                    : AppColors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(height: 8),
              Text(
                medicine.name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                medicine.formattedPrice,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.green,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Category Chip ────────────────────────────────────────────────────────────
/// Chip filter kategori obat dengan animasi selected state.
class CategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const CategoryChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.green : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.transparent : AppColors.border,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.green.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

// ─── Education Article Card ───────────────────────────────────────────────────
/// Card artikel edukasi untuk halaman edukasi dan home.
class EducationCard extends StatelessWidget {
  final String id;
  final String title;
  final String category;
  final String summary;
  final String datePublished;
  final String iconName;
  final VoidCallback? onTap;
  final bool compact;

  const EducationCard({
    super.key,
    required this.id,
    required this.title,
    required this.category,
    required this.summary,
    required this.datePublished,
    required this.iconName,
    this.onTap,
    this.compact = false,
  });

  static IconData _resolveIcon(String name) {
    const map = {
      'medication': AppIcons.medication_rounded,
      'local_pharmacy': AppIcons.local_pharmacy_rounded,
      'home': AppIcons.home_rounded,
      'health_and_safety': AppIcons.health_and_safety_rounded,
      'warning': AppIcons.warning_rounded,
      'biotech': AppIcons.biotech_rounded,
      'compare_arrows': AppIcons.compare_arrows_rounded,
      'support_agent': AppIcons.support_agent_rounded,
    };
    return map[name] ?? AppIcons.article_rounded;
  }

  @override
  Widget build(BuildContext context) {
    if (compact) return _buildCompact(context);
    return _buildFull(context);
  }

  Widget _buildFull(BuildContext context) {
    return Tactile3DButton(
      onPressed: onTap,
      height: null,
      width: double.infinity,
      backgroundColor: AppColors.surface,
      lipColor: const Color(0xFFD5DCE4),
      borderColor: AppColors.border,
      borderWidth: 1.3,
      borderRadius: 16,
      lipDepth: 3.5,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon area
          Container(
            width: 80,
            height: 90,
            decoration: BoxDecoration(
              color: AppColors.cyan.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                bottomRight: Radius.circular(14),
              ),
            ),
            child: Center(
              child: Icon(
                _resolveIcon(iconName),
                size: 36,
                color: AppColors.cyan,
              ),
            ),
          ),

          // Konten
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Kategori badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      category,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: AppColors.green,
                      ),
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 4),

                  Text(
                    summary,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 6),

                  Row(
                    children: [
                      const Icon(
                        AppIcons.calendar_today_outlined,
                        size: 10,
                        color: AppColors.textHint,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        datePublished,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textHint,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const Padding(
            padding: EdgeInsets.only(right: 12, top: 12),
            child: Icon(
              AppIcons.arrow_forward_ios,
              size: 12,
              color: AppColors.textHint,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    return Tactile3DButton(
      onPressed: onTap,
      width: 200,
      height: null,
      backgroundColor: AppColors.surface,
      lipColor: const Color(0xFFD5DCE4),
      borderColor: AppColors.border,
      borderWidth: 1.3,
      borderRadius: 16,
      lipDepth: 3.5,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _resolveIcon(iconName),
                  size: 24,
                  color: AppColors.cyan,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                category,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: AppColors.cyan,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Empty State Widget ───────────────────────────────────────────────────────
class EmptyStateWidget extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.textHint.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 56, color: AppColors.textHint),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textHint,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
