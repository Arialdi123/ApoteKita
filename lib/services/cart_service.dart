import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/medicine.dart';
import '../models/cart_item.dart';

/// Hasil operasi penambahan / modifikasi keranjang
class CartResult {
  final bool success;
  final String message;

  const CartResult({required this.success, required this.message});
}

/// Service pengelola Keranjang Belanja.
/// Sinkron dengan Cloud Firestore (koleksi 'carts') + reaktif dengan ChangeNotifier.
class CartService extends ChangeNotifier {
  // Singleton pattern
  static final CartService _instance = CartService._internal();
  factory CartService() => _instance;
  CartService._internal();

  final List<CartItem> _items = [];
  String? _activeUserId;
  int _sessionEpoch = 0;

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _cartsRef {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('carts');
    } catch (_) {
      return null;
    }
  }

  /// Sinkronkan keranjang dari Cloud Firestore berdasarkan userId aktif.
  /// Panggil dengan null saat logout untuk mengosongkan state lokal.
  Future<void> setUserAndSync(String? userId) async {
    final epoch = ++_sessionEpoch;
    if (userId == null || userId.isEmpty) {
      _activeUserId = null;
      _items.clear();
      notifyListeners();
      return;
    }

    final previousUserId = _activeUserId;
    _activeUserId = userId;
    if (previousUserId != null && previousUserId != userId) {
      _items.clear();
      notifyListeners();
    }

    final ref = _cartsRef;
    if (ref == null) return;

    try {
      final doc = await ref.doc(userId).get();
      if (epoch != _sessionEpoch || _activeUserId != userId) return;

      if (doc.exists && doc.data() != null) {
        final rawItems = doc.data()!['items'] as List<dynamic>? ?? [];
        final remoteItems = rawItems
            .map((e) => CartItem.fromMap(Map<String, dynamic>.from(e)))
            .toList();

        // Jika sebelumnya sempat ada item guest yang ditambahkan sebelum login,
        // gabungkan ke keranjang user lalu simpan ulang ke Firestore.
        if (previousUserId == null && _items.isNotEmpty) {
          for (final localItem in _items) {
            final idx = remoteItems
                .indexWhere((r) => r.medicineId == localItem.medicineId);
            if (idx != -1) {
              final combined =
                  (remoteItems[idx].quantity + localItem.quantity)
                      .clamp(1, remoteItems[idx].stock > 0 ? remoteItems[idx].stock : 999);
              remoteItems[idx].quantity = combined;
            } else {
              remoteItems.add(localItem);
            }
          }
          _items
            ..clear()
            ..addAll(remoteItems);
          notifyListeners();
          await _saveCartToFirestore();
        } else {
          _items
            ..clear()
            ..addAll(remoteItems);
          notifyListeners();
        }
      } else if (_items.isNotEmpty) {
        await _saveCartToFirestore();
      }
    } catch (e) {
      debugPrint('CartService Firestore sync notice: $e');
    }
  }

  Future<void> _saveCartToFirestore() async {
    final userId = _activeUserId;
    final ref = _cartsRef;
    if (userId == null || userId.isEmpty || ref == null) return;

    try {
      await ref.doc(userId).set({
        'userId': userId,
        'items': _items.map((i) => i.toMap()).toList(),
        'updatedAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('CartService Firestore save notice: $e');
    }
  }

  /// Daftar item di keranjang (unmodifiable list view)
  List<CartItem> get items => List.unmodifiable(_items);

  /// Daftar item yang dicentang untuk checkout
  List<CartItem> get selectedItems =>
      List.unmodifiable(_items.where((i) => i.isSelected));

  /// Apakah semua item di keranjang sedang dipilih
  bool get allSelected =>
      _items.isNotEmpty && _items.every((i) => i.isSelected);

  /// Jumlah seluruh unit item di keranjang
  int get totalItemCount =>
      _items.fold(0, (totalCount, item) => totalCount + item.quantity);

  /// Jumlah unit item yang dipilih untuk checkout
  int get selectedItemCount => _items
      .where((i) => i.isSelected)
      .fold(0, (totalCount, item) => totalCount + item.quantity);

  /// Subtotal harga semua item
  int get subtotal =>
      _items.fold(0, (totalPrice, item) => totalPrice + item.subtotal);

  /// Subtotal harga item yang dipilih untuk checkout
  int get selectedSubtotal => _items
      .where((i) => i.isSelected)
      .fold(0, (totalPrice, item) => totalPrice + item.subtotal);

  /// Cek apakah keranjang kosong
  bool get isEmpty => _items.isEmpty;

  /// Cek apakah keranjang berisi obat
  bool get isNotEmpty => _items.isNotEmpty;

  /// Dapatkan quantity obat tertentu di keranjang saat ini
  int getItemQuantity(String medicineId) {
    try {
      final existing = _items.firstWhere((item) => item.medicineId == medicineId);
      return existing.quantity;
    } catch (_) {
      return 0;
    }
  }

  /// Tambah obat ke keranjang
  CartResult addToCart(Medicine medicine, {int quantity = 1}) {
    if (quantity <= 0) {
      return const CartResult(
        success: false,
        message: 'Jumlah minimal adalah 1.',
      );
    }

    if (medicine.stock <= 0) {
      return const CartResult(
        success: false,
        message: 'Stok obat habis dan tidak dapat ditambahkan.',
      );
    }

    final existingIndex =
        _items.indexWhere((item) => item.medicineId == medicine.id);

    if (existingIndex != -1) {
      final existingItem = _items[existingIndex];
      final newQuantity = existingItem.quantity + quantity;

      if (newQuantity > medicine.stock) {
        return const CartResult(
          success: false,
          message: 'Jumlah melebihi stok yang tersedia.',
        );
      }

      existingItem.quantity = newQuantity;
      notifyListeners();
      _saveCartToFirestore();
      return const CartResult(
        success: true,
        message: 'Obat berhasil ditambahkan ke keranjang.',
      );
    } else {
      if (quantity > medicine.stock) {
        return const CartResult(
          success: false,
          message: 'Jumlah melebihi stok yang tersedia.',
        );
      }

      _items.add(CartItem.fromMedicine(medicine, quantity: quantity));
      notifyListeners();
      _saveCartToFirestore();
      return const CartResult(
        success: true,
        message: 'Obat berhasil ditambahkan ke keranjang.',
      );
    }
  }

  /// Perbarui quantity item di keranjang
  CartResult updateQuantity(String medicineId, int newQuantity) {
    final index = _items.indexWhere((item) => item.medicineId == medicineId);
    if (index == -1) {
      return const CartResult(
        success: false,
        message: 'Obat tidak ditemukan di keranjang.',
      );
    }

    final item = _items[index];

    if (newQuantity <= 0) {
      return const CartResult(
        success: false,
        message: 'Jumlah minimal adalah 1. Gunakan tombol hapus untuk membuang.',
      );
    }

    if (newQuantity > item.stock) {
      return const CartResult(
        success: false,
        message: 'Jumlah melebihi stok yang tersedia.',
      );
    }

    item.quantity = newQuantity;
    notifyListeners();
    _saveCartToFirestore();
    return const CartResult(
      success: true,
      message: 'Jumlah berhasil diperbarui.',
    );
  }

  /// Toggle pilihan centang satu item
  void toggleItemSelection(String medicineId) {
    final index = _items.indexWhere((item) => item.medicineId == medicineId);
    if (index == -1) return;
    _items[index].isSelected = !_items[index].isSelected;
    notifyListeners();
    _saveCartToFirestore();
  }

  /// Pilih atau batalkan pilihan semua item di keranjang
  void selectAll(bool selected) {
    for (final item in _items) {
      item.isSelected = selected;
    }
    notifyListeners();
    _saveCartToFirestore();
  }

  /// Hapus item yang sudah di-checkout (hanya yang dipilih)
  void removeSelectedItems() {
    _items.removeWhere((item) => item.isSelected);
    notifyListeners();
    _saveCartToFirestore();
  }

  /// Hapus satu item dari keranjang
  void removeFromCart(String medicineId) {
    _items.removeWhere((item) => item.medicineId == medicineId);
    notifyListeners();
    _saveCartToFirestore();
  }

  /// Kosongkan seluruh keranjang
  void clearCart() {
    _items.clear();
    notifyListeners();
    _saveCartToFirestore();
  }
}
