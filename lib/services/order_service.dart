import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import '../models/order.dart';
import '../models/cart_item.dart';
import '../models/notification.dart';
import '../data/order_data.dart';
import 'medicine_service.dart';
import 'notification_service.dart';

/// Service pengelola Pesanan dan Transaksi.
/// - Untuk role `user`: hanya memuat & memantau pesanan milik user aktif (`where('userId', isEqualTo: uid)`).
/// - Untuk role `apoteker`, `pegawai`, dan `admin`: memuat seluruh pesanan di Cloud Firestore.
/// - Dilengkapi pembersihan state saat logout agar tidak ada sisa data akun sebelumnya.
class OrderService extends ChangeNotifier {
  static final OrderService _instance = OrderService._internal();
  factory OrderService() => _instance;

  final List<Order> _orders = [];
  final List<Order> _userOrders = [];
  final List<Order> _offlineStore = List<Order>.from(initialDummyOrders);

  /// Menyimpan perubahan pesanan di memori sesi saat Firestore menolak penulisan
  /// (mis. akun demo/staf belum punya sesi Firebase) agar status tetap sinkron
  /// antar perpindahan akun selama aplikasi berjalan.
  final Map<String, Order> _localOrderOverrides = {};
  final Map<String, int> _overrideVersions = {};

  String? _activeUserId;
  bool _isStaffSession = false;
  int _orderCounter = 4;
  int _sessionEpoch = 0;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ordersSub;

  OrderService._internal();

  Order _cloneOrder(Order order) {
    return order.copyWith(
      items: order.items.map((item) => item.copyWith()).toList(),
    );
  }

  void _recordLocalOverride(Order order) {
    final cloned = _cloneOrder(order);
    _localOrderOverrides[order.id] = cloned;
    _overrideVersions[order.id] = (_overrideVersions[order.id] ?? 0) + 1;

    final offlineIdx = _offlineStore.indexWhere((o) => o.id == order.id);
    if (offlineIdx != -1) {
      _offlineStore[offlineIdx] = _cloneOrder(cloned);
    } else {
      _offlineStore.insert(0, _cloneOrder(cloned));
    }
  }

  List<Order> _applyLocalOverrides(
    List<Order> source, {
    String? filterUserId,
  }) {
    if (_localOrderOverrides.isEmpty) {
      final copy = List<Order>.from(source);
      _sortOrdersDesc(copy);
      return copy;
    }

    final merged = <Order>[];
    final seenIds = <String>{};
    for (final remoteOrder in source) {
      final override = _localOrderOverrides[remoteOrder.id];
      merged.add(override != null ? _cloneOrder(override) : remoteOrder);
      seenIds.add(remoteOrder.id);
    }
    for (final override in _localOrderOverrides.values) {
      if (seenIds.contains(override.id)) continue;
      if (filterUserId != null && override.userId != filterUserId) continue;
      merged.add(_cloneOrder(override));
    }
    _sortOrdersDesc(merged);
    return merged;
  }

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _ordersRef {
    if (!_isFirebaseReady) return null;
    try {
      return FirebaseFirestore.instance.collection('orders');
    } catch (_) {
      return null;
    }
  }

  /// Mendapatkan UID user yang sedang login (prioritas FirebaseAuth.currentUser.uid).
  String? resolveCurrentUserId([String? explicitUserId]) {
    if (explicitUserId != null && explicitUserId.isNotEmpty) {
      return explicitUserId;
    }
    if (_isFirebaseReady) {
      try {
        final fbUid = fb_auth.FirebaseAuth.instance.currentUser?.uid;
        if (fbUid != null && fbUid.isNotEmpty) {
          return fbUid;
        }
      } catch (_) {}
    }
    return _activeUserId;
  }

  /// Seed pesanan awal ke Firestore hanya jika koleksi 'orders' masih kosong.
  Future<void> seedIfEmpty() async {
    final ref = _ordersRef;
    if (ref == null) return;
    try {
      final snap = await ref.limit(1).get();
      if (snap.docs.isEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (final order in initialDummyOrders) {
          batch.set(ref.doc(order.id), order.toMap(), SetOptions(merge: true));
        }
        await batch.commit();
        debugPrint(
          '✅ Berhasil seeding ${initialDummyOrders.length} pesanan awal ke Firestore!',
        );
      }
    } catch (e) {
      debugPrint('OrderService seedIfEmpty notice: $e');
    }
  }

  /// Mengatur sesi aktif saat login/logout/pindah akun.
  /// Membersihkan data pesanan sebelumnya terlebih dahulu secara sinkron agar tidak bocor antar akun.
  Future<void> setUserSession({
    required String? userId,
    bool isStaff = false,
  }) async {
    final epoch = ++_sessionEpoch;
    final oldSub = _ordersSub;
    _ordersSub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }

    _orders.clear();
    _userOrders.clear();

    if (userId == null || userId.isEmpty) {
      _activeUserId = null;
      _isStaffSession = false;
      notifyListeners();
      return;
    }

    _activeUserId = userId;
    _isStaffSession = isStaff;

    final ref = _ordersRef;
    if (ref == null) {
      // Fallback offline / unit test (sinkron tanpa yield agar langsung siap)
      final base = isStaff
          ? _offlineStore
          : _offlineStore.where((o) => o.userId == userId).toList();
      final effective = _applyLocalOverrides(
        base,
        filterUserId: isStaff ? null : userId,
      );
      if (isStaff) {
        _orders.addAll(effective);
      } else {
        _userOrders.addAll(effective);
      }
      notifyListeners();
      return;
    }

    // Isi fallback offline sementara menunggu snapshot pertama dari Firestore
    final initialBase = isStaff
        ? _offlineStore
        : _offlineStore.where((o) => o.userId == userId).toList();
    final initialEffective = _applyLocalOverrides(
      initialBase,
      filterUserId: isStaff ? null : userId,
    );
    if (isStaff) {
      _orders.addAll(initialEffective);
    } else {
      _userOrders.addAll(initialEffective);
    }
    notifyListeners();

    // Dengarkan perubahan real-time sesuai hak akses role via .snapshots()
    final Query<Map<String, dynamic>> streamQuery =
        isStaff ? ref : ref.where('userId', isEqualTo: userId);

    _ordersSub = streamQuery.snapshots().listen(
      (snapshot) {
        if (epoch != _sessionEpoch) return;
        if (snapshot.docs.isEmpty && isStaff) {
          unawaited(seedIfEmpty());
        }
        final remote = snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return Order.fromMap(data);
        }).toList();
        final effective = _applyLocalOverrides(
          remote,
          filterUserId: isStaff ? null : userId,
        );

        if (isStaff) {
          _orders
            ..clear()
            ..addAll(effective);
        } else {
          _userOrders
            ..clear()
            ..addAll(effective);
        }
        notifyListeners();
      },
      onError: (e) {
        debugPrint('OrderService realtime listener notice: $e');
      },
    );
  }

  @override
  void dispose() {
    final oldSub = _ordersSub;
    _ordersSub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    super.dispose();
  }

  /// Membersihkan seluruh state pesanan di memori (dipakai saat logout).
  Future<void> clearOrders() => setUserSession(userId: null);

  /// Stream real-time pesanan khusus milik user yang sedang login:
  /// `where('userId', isEqualTo: FirebaseAuth.instance.currentUser!.uid)`.
  Stream<List<Order>> watchUserOrders({String? userId}) {
    final uid = resolveCurrentUserId(userId);
    if (uid == null || uid.isEmpty) {
      return Stream.value(const <Order>[]);
    }

    final ref = _ordersRef;
    if (ref == null) {
      final local = _applyLocalOverrides(
        _offlineStore.where((o) => o.userId == uid).toList(),
        filterUserId: uid,
      );
      return Stream.value(List<Order>.unmodifiable(local));
    }

    return ref.where('userId', isEqualTo: uid).snapshots().map((snapshot) {
      final rawFetched = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return Order.fromMap(data);
      }).toList();
      final fetched = _applyLocalOverrides(rawFetched, filterUserId: uid);

      if (_activeUserId == uid || _activeUserId == null) {
        _userOrders
          ..clear()
          ..addAll(fetched);
      }
      return List<Order>.unmodifiable(fetched);
    }).handleError((error) {
      debugPrint('OrderService watchUserOrders error: $error');
      return List<Order>.unmodifiable(
        _userOrders.where((o) => o.userId == uid),
      );
    });
  }

  /// Mengambil daftar pesanan khusus user tertentu satu kali dari Cloud Firestore.
  Future<List<Order>> fetchUserOrders({String? userId}) async {
    final uid = resolveCurrentUserId(userId);
    if (uid == null || uid.isEmpty) return const <Order>[];

    final ref = _ordersRef;
    if (ref == null) {
      final local = _applyLocalOverrides(
        _offlineStore.where((o) => o.userId == uid).toList(),
        filterUserId: uid,
      );
      _userOrders
        ..clear()
        ..addAll(local);
      notifyListeners();
      return List<Order>.unmodifiable(_userOrders);
    }

    try {
      final snapshot = await ref.where('userId', isEqualTo: uid).get();
      final rawFetched = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return Order.fromMap(data);
      }).toList();
      final fetched = _applyLocalOverrides(rawFetched, filterUserId: uid);

      _userOrders
        ..clear()
        ..addAll(fetched);
      notifyListeners();
      return List<Order>.unmodifiable(_userOrders);
    } catch (e) {
      debugPrint('OrderService fetchUserOrders notice: $e');
      return List<Order>.unmodifiable(_userOrders);
    }
  }

  /// Sinkronkan pesanan dari Cloud Firestore (memastikan listener `.snapshots()` aktif).
  Future<void> initFirestoreSync({String? userId, bool? isStaff}) async {
    final ref = _ordersRef;
    if (ref == null) return;

    final effectiveStaff = isStaff ?? _isStaffSession;
    final effectiveUserId =
        effectiveStaff ? (_activeUserId ?? 'staff') : resolveCurrentUserId(userId);

    if (effectiveUserId == null || effectiveUserId.isEmpty) {
      await seedIfEmpty();
      return;
    }

    await setUserSession(
      userId: effectiveUserId,
      isStaff: effectiveStaff,
    );
  }

  void _sortOrdersDesc(List<Order> list) {
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Daftar seluruh pesanan (digunakan dashboard Apoteker, Pegawai, dan Admin).
  List<Order> get orders => List.unmodifiable(_orders);

  /// Daftar pesanan terfilter khusus user yang sedang login.
  List<Order> get userOrders {
    final uid = resolveCurrentUserId();
    if (uid == null || uid.isEmpty) return const <Order>[];
    return List.unmodifiable(_userOrders.where((o) => o.userId == uid));
  }

  /// Dapatkan daftar pesanan dengan filter userId & status opsional.
  List<Order> getOrders({String? userId, OrderStatus? statusFilter}) {
    final source = userId != null && !_isStaffSession ? _userOrders : _orders;
    return source.where((order) {
      if (userId != null && order.userId != userId) return false;
      if (statusFilter != null && order.orderStatus != statusFilter) return false;
      return true;
    }).toList();
  }

  /// Dapatkan pesanan berdasarkan ID (cek _userOrders lalu _orders).
  Order? getOrderById(String orderId) {
    for (final order in _userOrders) {
      if (order.id == orderId) return order;
    }
    for (final order in _orders) {
      if (order.id == orderId) return order;
    }
    return null;
  }

  Order _buildNewOrder({
    required String userId,
    required List<CartItem> items,
    required PickupMethod pickupMethod,
    required PaymentMethod paymentMethod,
    String? deliveryAddress,
  }) {
    final now = DateTime.now();
    final dateStr =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final uniqueSuffix =
        (now.millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    final id =
        'ORD-$dateStr-${_orderCounter.toString().padLeft(3, '0')}-$uniqueSuffix';
    _orderCounter++;

    final subtotal = items.fold(0, (totalSum, item) => totalSum + item.subtotal);
    final shippingCost = pickupMethod.shippingCost;
    final total = subtotal + shippingCost;

    return Order(
      id: id,
      userId: userId,
      items: items.map((item) => item.copyWith()).toList(),
      subtotal: subtotal,
      shippingCost: shippingCost,
      total: total,
      pickupMethod: pickupMethod,
      deliveryAddress: deliveryAddress,
      paymentMethod: paymentMethod,
      paymentStatus: PaymentStatus.pending,
      orderStatus: (paymentMethod == PaymentMethod.payAtPharmacy ||
              paymentMethod == PaymentMethod.cod)
          ? OrderStatus.needsProcessing
          : OrderStatus.pending,
      createdAt: now,
    );
  }

  void _registerOrderLocally(Order newOrder) {
    _recordLocalOverride(newOrder);
    if (_activeUserId == null || _activeUserId == newOrder.userId) {
      _userOrders.insert(0, newOrder);
    }
    if (_isStaffSession) {
      _orders.insert(0, newOrder);
    }
    notifyListeners();
  }

  /// Buat pesanan baru dan kurangi stok semua obat secara atomik dalam satu Firestore Transaction.
  /// Jika ada stok yang tidak mencukupi, transaksi dibatalkan dan melempar [InsufficientStockException].
  Future<Order> createOrderAtomic({
    required String userId,
    required List<CartItem> items,
    required PickupMethod pickupMethod,
    required PaymentMethod paymentMethod,
    String? deliveryAddress,
  }) async {
    final newOrder = _buildNewOrder(
      userId: userId,
      items: items,
      pickupMethod: pickupMethod,
      paymentMethod: paymentMethod,
      deliveryAddress: deliveryAddress,
    );

    await MedicineService().reduceStockForOrder(
      newOrder.items,
      orderToCreate: newOrder,
    );

    _registerOrderLocally(newOrder);
    return newOrder;
  }

  /// Buat pesanan baru dan simpan ke Cloud Firestore.
  Order createOrder({
    required String userId,
    required List<CartItem> items,
    required PickupMethod pickupMethod,
    required PaymentMethod paymentMethod,
    String? deliveryAddress,
  }) {
    final newOrder = _buildNewOrder(
      userId: userId,
      items: items,
      pickupMethod: pickupMethod,
      paymentMethod: paymentMethod,
      deliveryAddress: deliveryAddress,
    );

    _registerOrderLocally(newOrder);

    // Simpan ke Cloud Firestore di latar belakang
    _saveOrderToFirestore(newOrder);

    return newOrder;
  }

  /// Menyimpan pesanan ke Cloud Firestore
  Future<void> _saveOrderToFirestore(Order order) async {
    final version = _overrideVersions[order.id];
    final ref = _ordersRef;
    if (ref == null) return;
    try {
      await ref.doc(order.id).set(order.toMap(), SetOptions(merge: true));
      if (_overrideVersions[order.id] == version) {
        _localOrderOverrides.remove(order.id);
      }
      debugPrint('✅ Pesanan ${order.id} berhasil disimpan ke Cloud Firestore!');
    } catch (e) {
      debugPrint('⚠️ Gagal menyimpan pesanan ke Cloud Firestore (pakai override sesi): $e');
    }
  }

  Order? _findMutableOrder(String orderId) {
    for (final o in _userOrders) {
      if (o.id == orderId) return o;
    }
    for (final o in _orders) {
      if (o.id == orderId) return o;
    }
    for (final o in _offlineStore) {
      if (o.id == orderId) return o;
    }
    return null;
  }

  /// Update status pembayaran
  bool updatePaymentStatus(String orderId, PaymentStatus status) {
    final order = _findMutableOrder(orderId);
    if (order == null) return false;

    final prevOrderStatus = order.orderStatus;
    final prevPaymentStatus = order.paymentStatus;
    order.paymentStatus = status;

    // Jika pembayaran lunas dan status masih menunggu bayar/konfirmasi, ubah ke perlu diproses
    if (status == PaymentStatus.paid &&
        (order.orderStatus == OrderStatus.pending ||
            order.orderStatus == OrderStatus.waitingConfirmation)) {
      order.orderStatus = OrderStatus.needsProcessing;
    }

    _recordLocalOverride(order);
    notifyListeners();
    _saveOrderToFirestore(order);

    if (order.orderStatus != prevOrderStatus) {
      unawaited(
        NotificationService().createNotification(
          userId: order.userId,
          title: 'Status Pesanan Diperbarui',
          body:
              'Pembayaran ${order.id} terverifikasi, pesanan kini berstatus ${order.orderStatus.label}.',
          type: NotificationTypes.order,
          referenceId: order.id,
        ),
      );
    } else if (status != prevPaymentStatus && status == PaymentStatus.paid) {
      unawaited(
        NotificationService().createNotification(
          userId: order.userId,
          title: 'Pembayaran Terverifikasi',
          body: 'Pembayaran untuk pesanan ${order.id} telah ditandai Lunas.',
          type: NotificationTypes.order,
          referenceId: order.id,
        ),
      );
    }

    return true;
  }

  /// Update status pesanan
  bool updateOrderStatus(String orderId, OrderStatus status) {
    final order = _findMutableOrder(orderId);
    if (order == null) return false;

    if (status == OrderStatus.cancelled) {
      if (order.orderStatus == OrderStatus.completed ||
          order.orderStatus == OrderStatus.cancelled) {
        return false;
      }
      unawaited(cancelOrder(orderId));
      return true;
    }

    final prevStatus = order.orderStatus;
    order.orderStatus = status;
    _recordLocalOverride(order);
    notifyListeners();
    _saveOrderToFirestore(order);

    if (prevStatus != status) {
      unawaited(
        NotificationService().createNotification(
          userId: order.userId,
          title: 'Status Pesanan Diperbarui',
          body: 'Pesanan ${order.id} sekarang berstatus ${status.label}.',
          type: NotificationTypes.order,
          referenceId: order.id,
        ),
      );
    }

    return true;
  }

  /// Konfirmasi pesanan telah diterima pengguna
  bool confirmReceived(String orderId) {
    final order = _findMutableOrder(orderId);
    if (order == null) return false;

    final prevStatus = order.orderStatus;
    order.orderStatus = OrderStatus.completed;
    if (order.paymentMethod == PaymentMethod.payAtPharmacy ||
        order.paymentMethod == PaymentMethod.cod) {
      order.paymentStatus = PaymentStatus.paid;
    }

    _recordLocalOverride(order);
    notifyListeners();
    _saveOrderToFirestore(order);

    if (prevStatus != OrderStatus.completed) {
      unawaited(
        NotificationService().createNotification(
          userId: order.userId,
          title: 'Pesanan Selesai',
          body: 'Pesanan ${order.id} telah selesai. Terima kasih telah berbelanja!',
          type: NotificationTypes.order,
          referenceId: order.id,
        ),
      );
    }

    return true;
  }

  /// Batalkan pesanan dan kembalikan stok obat secara atomik via Firestore Transaction.
  Future<bool> cancelOrder(String orderId) async {
    final order = _findMutableOrder(orderId);
    if (order == null) return false;
    if (order.orderStatus == OrderStatus.completed ||
        order.orderStatus == OrderStatus.cancelled) {
      return false; // Pesanan selesai atau sudah dibatalkan tidak diproses ulang
    }

    final groupedQty = <String, int>{};
    for (final item in order.items) {
      if (item.quantity <= 0) continue;
      groupedQty[item.medicineId] =
          (groupedQty[item.medicineId] ?? 0) + item.quantity;
    }

    final ref = _ordersRef;
    if (ref != null) {
      final medRef = FirebaseFirestore.instance.collection('medicines');
      final restoredStocks = <String, int>{};
      var cancelledInFirestore = false;

      try {
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          // 1. Fase READ: baca dokumen pesanan & semua dokumen obat terkait
          final orderDocRef = ref.doc(orderId);
          final orderSnap = await transaction.get(orderDocRef);

          if (orderSnap.exists && orderSnap.data() != null) {
            final remoteStatus = orderSnap.data()!['orderStatus']?.toString();
            if (remoteStatus == OrderStatus.completed.name ||
                remoteStatus == OrderStatus.cancelled.name) {
              return;
            }
          }

          final medSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
          for (final medId in groupedQty.keys) {
            medSnapshots[medId] = await transaction.get(medRef.doc(medId));
          }

          // 2. Fase WRITE: kembalikan stok obat & ubah status pesanan menjadi cancelled
          for (final entry in groupedQty.entries) {
            final snap = medSnapshots[entry.key]!;
            final data = snap.data();
            if (snap.exists && data != null) {
              final current = (data['stock'] as num?)?.toInt() ?? 0;
              final next = current + entry.value;
              transaction.update(medRef.doc(entry.key), {'stock': next});
              restoredStocks[entry.key] = next;
            }
          }

          if (orderSnap.exists) {
            transaction.update(orderDocRef, {
              'orderStatus': OrderStatus.cancelled.name,
            });
          } else {
            transaction.set(
              orderDocRef,
              {
                ...order.toMap(),
                'orderStatus': OrderStatus.cancelled.name,
              },
              SetOptions(merge: true),
            );
          }
          cancelledInFirestore = true;
        });

        if (!cancelledInFirestore) {
          order.orderStatus = OrderStatus.cancelled;
          _recordLocalOverride(order);
          notifyListeners();
          return false;
        }

        order.orderStatus = OrderStatus.cancelled;
        MedicineService().applyLocalStockUpdates(
          restoredStocks,
          recordOverride: false,
        );
        notifyListeners();
        unawaited(
          NotificationService().createNotification(
            userId: order.userId,
            title: 'Pesanan Dibatalkan',
            body: 'Pesanan ${order.id} dibatalkan dan stok obat telah dikembalikan.',
            type: NotificationTypes.order,
            referenceId: order.id,
          ),
        );
        return true;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied' && e.code != 'unavailable') {
          rethrow;
        }
        debugPrint(
          '⚠️ Firestore cancelOrder fallback ke override sesi (${e.code}): ${e.message}',
        );
      }
    }

    // Fallback offline / unit test / permission-denied: ubah status & kembalikan stok secara lokal
    order.orderStatus = OrderStatus.cancelled;
    _recordLocalOverride(order);
    if (ref == null) {
      await MedicineService().restoreStockForOrder(order.items);
    } else {
      final localRestored = <String, int>{};
      for (final entry in groupedQty.entries) {
        final med = MedicineService().getMedicineByIdSync(entry.key);
        if (med != null) {
          localRestored[entry.key] = med.stock + entry.value;
        }
      }
      MedicineService().applyLocalStockUpdates(localRestored);
    }
    notifyListeners();
    unawaited(
      NotificationService().createNotification(
        userId: order.userId,
        title: 'Pesanan Dibatalkan',
        body: 'Pesanan ${order.id} dibatalkan dan stok obat telah dikembalikan.',
        type: NotificationTypes.order,
        referenceId: order.id,
      ),
    );
    return true;
  }

  /// Unggah bukti pembayaran manual oleh pelanggan -> status berubah ke Menunggu Konfirmasi
  bool uploadPaymentProof(
    String orderId, {
    required String proofBase64,
    String? note,
  }) {
    final order = _findMutableOrder(orderId);
    if (order == null) return false;

    order.paymentProofBase64 = proofBase64;
    order.paymentProofNote = note?.trim();
    order.paymentProofUploadedAt = DateTime.now();
    if (order.orderStatus == OrderStatus.pending) {
      order.orderStatus = OrderStatus.waitingConfirmation;
    }

    _recordLocalOverride(order);
    notifyListeners();
    _saveOrderToFirestore(order);
    return true;
  }

  /// Laporkan masalah pesanan
  bool reportProblem(
    String orderId, {
    required String category,
    required String description,
  }) {
    final order = _findMutableOrder(orderId);
    if (order == null) return false;

    order.problemReport = OrderProblemReport(
      category: category,
      description: description,
      reportedAt: DateTime.now(),
    );
    order.orderStatus = OrderStatus.reported;

    _recordLocalOverride(order);
    notifyListeners();
    _saveOrderToFirestore(order);

    return true;
  }

  /// Tandai laporan masalah pesanan selesai ditangani oleh Pegawai/Apoteker/Admin
  bool resolveProblemReport(
    String orderId, {
    String status = 'Selesai Ditangani',
  }) {
    final order = _findMutableOrder(orderId);
    if (order == null || order.problemReport == null) return false;

    final old = order.problemReport!;
    order.problemReport = OrderProblemReport(
      category: old.category,
      description: old.description,
      reportedAt: old.reportedAt,
      status: status,
    );
    _recordLocalOverride(order);
    notifyListeners();
    _saveOrderToFirestore(order);
    return true;
  }
}
