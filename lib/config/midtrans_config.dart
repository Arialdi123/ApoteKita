/// Konfigurasi Midtrans untuk aplikasi Flutter.
///
/// Nilai dibaca saat build/run menggunakan:
/// `flutter run --dart-define-from-file=.env`
///
/// Catatan keamanan: `MIDTRANS_SERVER_KEY` tidak boleh disimpan atau dipakai
/// di sisi client (Flutter Web/APK). Gunakan `backendUrl` untuk membuat
/// Snap Token di backend/Cloud Function.
class MidtransConfig {
  MidtransConfig._();

  static const bool isProduction = bool.fromEnvironment(
    'MIDTRANS_IS_PRODUCTION',
    defaultValue: false,
  );

  static const String merchantId = String.fromEnvironment(
    'MIDTRANS_MERCHANT_ID',
  );

  static const String clientKey = String.fromEnvironment(
    'MIDTRANS_CLIENT_KEY',
  );

  static const String backendUrl = String.fromEnvironment(
    'MIDTRANS_BACKEND_URL',
  );

  static String get snapJsUrl => isProduction
      ? 'https://app.midtrans.com/snap/snap.js'
      : 'https://app.sandbox.midtrans.com/snap/snap.js';

  static String get snapBaseUrl => isProduction
      ? 'https://app.midtrans.com/snap/v2/vtweb'
      : 'https://app.sandbox.midtrans.com/snap/v2/vtweb';

  static String get apiBaseUrl => isProduction
      ? 'https://api.midtrans.com/v2'
      : 'https://api.sandbox.midtrans.com/v2';

  /// Mengecek apakah Client Key & Backend URL sudah terisi.
  static bool get isConfigured =>
      clientKey.trim().isNotEmpty && backendUrl.trim().isNotEmpty;
}
