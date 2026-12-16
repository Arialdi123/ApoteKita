import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../utils/prescription_image_helper.dart';

/// Widget untuk menampilkan thumbnail foto resep (`imageUrl`, `imageBase64`, atau `memoryBytes`)
/// dan membukanya dalam dialog zoomable (`InteractiveViewer`) saat di-tap.
class PrescriptionImagePreview extends StatelessWidget {
  final String? imageUrl;
  final String? imageBase64;
  final Uint8List? memoryBytes;
  final double height;
  final String? title;

  const PrescriptionImagePreview({
    super.key,
    this.imageUrl,
    this.imageBase64,
    this.memoryBytes,
    this.height = 140,
    this.title,
  });

  Uint8List? get _resolvedBytes =>
      memoryBytes ?? PrescriptionImageHelper.tryDecodeBase64(imageBase64);

  bool get hasRenderableImage =>
      _resolvedBytes != null || (imageUrl != null && imageUrl!.isNotEmpty);

  void _openZoomViewer(BuildContext context) {
    final bytes = _resolvedBytes;
    final url = imageUrl;
    if (bytes == null && (url == null || url.isEmpty)) return;

    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: SizedBox(
          width: MediaQuery.of(ctx).size.width * 0.92,
          height: MediaQuery.of(ctx).size.height * 0.80,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 5.0,
                    child: Center(
                      child: bytes != null
                          ? Image.memory(
                              bytes,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(
                                  AppIcons.broken_image_outlined,
                                  color: Colors.white70,
                                  size: 48,
                                ),
                              ),
                            )
                          : Image.network(
                              url!,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(
                                  AppIcons.broken_image_outlined,
                                  color: Colors.white70,
                                  size: 48,
                                ),
                              ),
                            ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(
                        AppIcons.close_rounded,
                        color: Colors.white,
                      ),
                      tooltip: 'Tutup',
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          title != null
                              ? '$title • Cubit / scroll untuk memperbesar'
                              : 'Cubit / scroll untuk memperbesar',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                      ),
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
    final bytes = _resolvedBytes;
    final url = imageUrl;
    if (bytes == null && (url == null || url.isEmpty)) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      onTap: () => _openZoomViewer(context),
      child: Container(
        height: height,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bytes != null)
              Image.memory(
                bytes,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Center(
                  child: Icon(
                    AppIcons.broken_image_outlined,
                    color: AppColors.textHint,
                    size: 32,
                  ),
                ),
              )
            else
              Image.network(
                url!,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.cyan),
                  );
                },
                errorBuilder: (_, _, _) => const Center(
                  child: Icon(
                    AppIcons.broken_image_outlined,
                    color: AppColors.textHint,
                    size: 32,
                  ),
                ),
              ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      AppIcons.zoom_in_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Perbesar Foto',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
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
    );
  }
}
