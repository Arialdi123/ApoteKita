import '../config/midtrans_config.dart';
import '../models/order.dart';
import '../models/user.dart';
import 'midtrans_platform_io.dart'
    if (dart.library.html) 'midtrans_platform_web.dart' as platform;

class MidtransSnapResult {
  final String token;
  final String redirectUrl;

  const MidtransSnapResult({
    required this.token,
    required this.redirectUrl,
  });
}

class MidtransStatusResult {
  final String orderId;
  final String transactionStatus;
  final String? paymentType;

  const MidtransStatusResult({
    required this.orderId,
    required this.transactionStatus,
    this.paymentType,
  });

  bool get isPaid =>
      transactionStatus == 'settlement' || transactionStatus == 'capture';

  bool get isFailed =>
      transactionStatus == 'expire' ||
      transactionStatus == 'cancel' ||
      transactionStatus == 'deny';
}

/// Service penghubung Flutter ke Backend Midtrans Sandbox/Production.
class MidtransService {
  MidtransService._internal();
  static final MidtransService _instance = MidtransService._internal();
  factory MidtransService() => _instance;

  String get _baseUrl {
    final url = MidtransConfig.backendUrl.trim();
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  /// Membuat transaksi Snap di Midtrans melalui backend.
  Future<MidtransSnapResult> createSnapTransaction({
    required Order order,
    User? customer,
  }) async {
    if (!MidtransConfig.isConfigured) {
      throw StateError(
        'Konfigurasi Midtrans belum aktif. Jalankan dengan --dart-define-from-file=.env',
      );
    }

    final itemDetails = <Map<String, dynamic>>[
      for (final item in order.items)
        {
          'id': item.medicineId,
          'price': item.price,
          'quantity': item.quantity,
          'name': item.medicineName.length > 50
              ? item.medicineName.substring(0, 50)
              : item.medicineName,
        },
      if (order.shippingCost > 0)
        {
          'id': 'SHIPPING',
          'price': order.shippingCost,
          'quantity': 1,
          'name': 'Ongkos Kirim',
        },
    ];

    final payload = <String, dynamic>{
      'orderId': order.id,
      'grossAmount': order.total,
      'itemDetails': itemDetails,
      if (customer != null)
        'customerDetails': {
          'first_name': customer.name,
          if (customer.email.isNotEmpty) 'email': customer.email,
          if (customer.phone.isNotEmpty) 'phone': customer.phone,
        },
    };

    final data = await platform.postJson(
      '$_baseUrl/create-transaction',
      payload,
    );

    final token = (data['token'] ?? '').toString();
    final redirectUrl = (data['redirect_url'] ?? '').toString();
    if (token.isEmpty || redirectUrl.isEmpty) {
      throw Exception(
        'Midtrans tidak mengembalikan token/redirect_url: $data',
      );
    }

    return MidtransSnapResult(token: token, redirectUrl: redirectUrl);
  }

  /// Mengecek status transaksi Midtrans dari backend.
  Future<MidtransStatusResult> checkTransactionStatus(String orderId) async {
    if (!MidtransConfig.isConfigured) {
      throw StateError(
        'Konfigurasi Midtrans belum aktif. Jalankan dengan --dart-define-from-file=.env',
      );
    }

    final data = await platform.getJson(
      '$_baseUrl/status/${Uri.encodeComponent(orderId)}',
    );

    return MidtransStatusResult(
      orderId: (data['order_id'] ?? orderId).toString(),
      transactionStatus: (data['transaction_status'] ?? 'pending').toString(),
      paymentType: data['payment_type']?.toString(),
    );
  }

  /// Membuka halaman pembayaran Snap Midtrans (tab baru di Web).
  /// Mengembalikan `false` jika platform tidak mendukung buka browser otomatis.
  bool openPaymentPage(String redirectUrl) {
    return platform.openExternalUrl(redirectUrl);
  }
}
