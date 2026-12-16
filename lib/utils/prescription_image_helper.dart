import 'dart:convert';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Exception validasi ukuran atau format foto resep.
class PrescriptionImageValidationException implements Exception {
  final String message;

  const PrescriptionImageValidationException(this.message);

  @override
  String toString() => message;
}

/// Hasil pemrosesan & kompresi foto resep.
class ProcessedPrescriptionImage {
  final Uint8List bytes;
  final String base64Data;
  final int width;
  final int height;
  final int originalBytesCount;
  final int compressedBytesCount;

  const ProcessedPrescriptionImage({
    required this.bytes,
    required this.base64Data,
    required this.width,
    required this.height,
    required this.originalBytesCount,
    required this.compressedBytesCount,
  });

  double get base64SizeKb => base64Data.length / 1024;
  double get compressedSizeKb => compressedBytesCount / 1024;
}

/// Helper untuk memvalidasi, mengubah ukuran (maks 800px), mengompresi (JPEG 70%),
/// dan menyiapkan payload base64 < 500 KB untuk foto resep dokter.
class PrescriptionImageHelper {
  PrescriptionImageHelper._();

  static const int maxDimensionPx = 800;
  static const int jpegQuality = 70;

  /// Batas maksimal file input mentah sebelum kompresi (10 MB) agar tidak membebani memori.
  static const int maxRawInputBytes = 10 * 1024 * 1024;

  /// Batas maksimal payload base64 untuk disimpan ke dokumen Firestore (< 500 KB).
  static const int maxFirestorePayloadBytes = 500 * 1024;

  /// Memvalidasi dan mengompresi [rawBytes] gambar menjadi JPEG kualitas 70% dengan
  /// sisi terpanjang maksimal 800px serta batas ukuran akhir < [maxPayloadBytes] (default 500 KB).
  static ProcessedPrescriptionImage processRawBytes(
    Uint8List rawBytes, {
    int maxRawBytes = maxRawInputBytes,
    int maxPayloadBytes = maxFirestorePayloadBytes,
  }) {
    if (rawBytes.isEmpty) {
      throw const PrescriptionImageValidationException(
        'File gambar kosong atau gagal dibaca.',
      );
    }

    if (rawBytes.length > maxRawBytes) {
      final sizeMb = (rawBytes.length / (1024 * 1024)).toStringAsFixed(1);
      final limitMb = (maxRawBytes / (1024 * 1024)).toStringAsFixed(0);
      throw PrescriptionImageValidationException(
        'Ukuran file terlalu besar ($sizeMb MB). Maksimal file yang diizinkan $limitMb MB.',
      );
    }

    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw const PrescriptionImageValidationException(
        'Format file tidak didukung. Gunakan gambar JPG, PNG, atau WebP.',
      );
    }

    final oriented = img.bakeOrientation(decoded);
    img.Image resized = oriented;
    if (oriented.width > maxDimensionPx || oriented.height > maxDimensionPx) {
      if (oriented.width >= oriented.height) {
        resized = img.copyResize(oriented, width: maxDimensionPx);
      } else {
        resized = img.copyResize(oriented, height: maxDimensionPx);
      }
    }

    // Flatten alpha channel (mis. PNG transparan) ke latar putih sebelum encode JPEG
    // agar background foto resep tidak berubah menjadi hitam pekat.
    if (resized.hasAlpha) {
      final whiteBg = img.Image(width: resized.width, height: resized.height);
      img.fill(whiteBg, color: img.ColorRgb8(255, 255, 255));
      resized = img.compositeImage(whiteBg, resized);
    }

    final compressed = Uint8List.fromList(
      img.encodeJpg(resized, quality: jpegQuality),
    );
    final base64Str = base64Encode(compressed);

    if (base64Str.length >= maxPayloadBytes) {
      final resultKb = (base64Str.length / 1024).toStringAsFixed(0);
      final limitKb = (maxPayloadBytes / 1024).toStringAsFixed(0);
      throw PrescriptionImageValidationException(
        'Ukuran foto setelah kompresi ($resultKb KB) melebihi batas $limitKb KB. Pilih foto yang lebih kecil atau potong area resep saja.',
      );
    }

    return ProcessedPrescriptionImage(
      bytes: compressed,
      base64Data: base64Str,
      width: resized.width,
      height: resized.height,
      originalBytesCount: rawBytes.length,
      compressedBytesCount: compressed.length,
    );
  }

  /// Decode string base64 menjadi byte gambar secara aman.
  static Uint8List? tryDecodeBase64(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }
}
