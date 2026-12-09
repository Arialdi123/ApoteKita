import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apotek_kita/main.dart';
import 'package:apotek_kita/models/cart_item.dart';
import 'package:apotek_kita/models/consultation.dart';
import 'package:apotek_kita/models/medicine.dart';
import 'package:apotek_kita/models/order.dart';
import 'package:apotek_kita/models/user.dart';
import 'package:apotek_kita/screens/auth/login_screen.dart';
import 'package:apotek_kita/screens/user/orders_screen.dart';
import 'package:apotek_kita/services/auth_service.dart';
import 'package:apotek_kita/services/cart_service.dart';
import 'package:apotek_kita/services/consultation_service.dart';
import 'package:apotek_kita/services/medicine_service.dart';
import 'package:apotek_kita/services/order_service.dart';

void main() {
  testWidgets('ApoteKitaApp renders LoginScreen when logged out',
      (WidgetTester tester) async {
    await AuthService().logout();
    await tester.pumpWidget(const ApoteKitaApp());
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  group('AuthService & Multi-Role', () {
    test('login works for all 4 built-in roles and logout clears state',
        () async {
      final auth = AuthService();

      for (final entry in {
        'user@apotekkita.com': UserRole.user,
        'apoteker@apotekkita.com': UserRole.apoteker,
        'pegawai@apotekkita.com': UserRole.pegawai,
        'admin@apotekkita.com': UserRole.admin,
      }.entries) {
        final res = await auth.login(email: entry.key, password: '123456');
        expect(res.success, isTrue);
        expect(auth.currentUser?.role, entry.value);
      }

      await auth.logout();
      expect(auth.isLoggedIn, isFalse);
    });

    test('admin can add, update role, and delete managed user', () async {
      final auth = AuthService();
      final uniqueEmail =
          'staf.${DateTime.now().millisecondsSinceEpoch}@apotekkita.com';

      final addRes = await auth.addManagedUser(
        name: 'Staf Uji',
        email: uniqueEmail,
        phone: '08111111111',
        password: 'password123',
        role: UserRole.pegawai,
      );
      expect(addRes.success, isTrue);
      final userId = addRes.user!.id;

      await auth.updateUserRole(userId, UserRole.apoteker);
      expect(
        auth.allUsers.firstWhere((u) => u.id == userId).role,
        UserRole.apoteker,
      );

      final deleted = await auth.deleteManagedUser(userId);
      expect(deleted, isTrue);
      expect(auth.allUsers.any((u) => u.id == userId), isFalse);
    });

    test('register, update allergies, and change password work', () async {
      final auth = AuthService();
      final email =
          'baru.${DateTime.now().millisecondsSinceEpoch}@apotekkita.com';

      final reg = await auth.register(
        name: 'User Baru',
        email: email,
        phone: '081222333444',
        password: 'oldpassword',
      );
      expect(reg.success, isTrue);

      await auth.updateCurrentUserAllergies(['Sulfa', 'Aspirin']);
      expect(auth.currentUser?.allergies, ['Sulfa', 'Aspirin']);

      final pwdRes = await auth.changePassword(
        oldPassword: 'oldpassword',
        newPassword: 'newpassword123',
      );
      expect(pwdRes.success, isTrue);

      await auth.logout();
      final relogin = await auth.login(
        email: email,
        password: 'newpassword123',
      );
      expect(relogin.success, isTrue);
      await auth.logout();
    });

    test(
        'atomic checkout prevents overselling, rolls back on failure, and cancel restores stock',
        () async {
      final medService = MedicineService();
      final orderService = OrderService();

      // Siapkan 2 obat: satu stok 5, satu stok 1
      final medEnough = await medService.addMedicine(
        const Medicine(
          id: 'med-tx-enough',
          name: 'Vitamin Uji Stok',
          category: MedicineCategory.vitamin,
          price: 10000,
          stock: 5,
          imageIcon: 'medication',
          description: 'Uji transaksi',
          indication: 'Uji',
          ingredients: 'Vit C',
          dosage: '1x1',
          sideEffects: '-',
          warning: '-',
        ),
      );
      final medLimited = await medService.addMedicine(
        const Medicine(
          id: 'med-tx-limited',
          name: 'Obat Terbatas 100 mg',
          category: MedicineCategory.obatBebas,
          price: 15000,
          stock: 1,
          imageIcon: 'medication',
          description: 'Uji race condition',
          indication: 'Uji',
          ingredients: 'Zat X',
          dosage: '1x1',
          sideEffects: '-',
          warning: '-',
        ),
      );

      // 1. Gagal checkout saat salah satu item kurang -> stok medEnough TIDAK berkurang (tetap 5)
      await expectLater(
        orderService.createOrderAtomic(
          userId: 'user-fail',
          items: [
            CartItem.fromMedicine(medEnough, quantity: 2),
            CartItem.fromMedicine(medLimited, quantity: 3),
          ],
          pickupMethod: PickupMethod.pickup,
          paymentMethod: PaymentMethod.bankTransfer,
        ),
        throwsA(
          isA<InsufficientStockException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Obat Terbatas 100 mg'),
              contains('sisa 1'),
              contains('diminta 3'),
            ),
          ),
        ),
      );
      expect(medService.getMedicineByIdSync(medEnough.id)?.stock, 5);
      expect(medService.getMedicineByIdSync(medLimited.id)?.stock, 1);

      // 2. Stok 1, dua akun checkout bersamaan -> hanya 1 yang berhasil
      var successCount = 0;
      var failCount = 0;
      Order? wonOrder;

      await Future.wait([
        orderService
            .createOrderAtomic(
              userId: 'user-race-1',
              items: [CartItem.fromMedicine(medLimited, quantity: 1)],
              pickupMethod: PickupMethod.pickup,
              paymentMethod: PaymentMethod.bankTransfer,
            )
            .then((o) {
          successCount++;
          wonOrder = o;
        }).catchError((e) {
          if (e is InsufficientStockException) failCount++;
        }),
        orderService
            .createOrderAtomic(
              userId: 'user-race-2',
              items: [CartItem.fromMedicine(medLimited, quantity: 1)],
              pickupMethod: PickupMethod.pickup,
              paymentMethod: PaymentMethod.bankTransfer,
            )
            .then((o) {
          successCount++;
          wonOrder = o;
        }).catchError((e) {
          if (e is InsufficientStockException) failCount++;
        }),
      ]);

      expect(successCount, 1);
      expect(failCount, 1);
      expect(medService.getMedicineByIdSync(medLimited.id)?.stock, 0);
      expect(wonOrder, isNotNull);

      // 3. Batalkan pesanan -> stok kembali ke 1 (dan cancel ulang tidak menggandakan stok)
      final cancelledFirst = await orderService.cancelOrder(wonOrder!.id);
      expect(cancelledFirst, isTrue);
      expect(
        orderService.getOrderById(wonOrder!.id)?.orderStatus,
        OrderStatus.cancelled,
      );
      expect(medService.getMedicineByIdSync(medLimited.id)?.stock, 1);

      final cancelledSecond = await orderService.cancelOrder(wonOrder!.id);
      expect(cancelledSecond, isFalse);
      expect(medService.getMedicineByIdSync(medLimited.id)?.stock, 1);

      await medService.deleteMedicine(medEnough.id);
      await medService.deleteMedicine(medLimited.id);
    });
  });

  group('MedicineService, CartService & OrderService', () {
    test('medicine CRUD, cart operations, checkout, and order lifecycle',
        () async {
      final medService = MedicineService();
      final cartService = CartService();
      final orderService = OrderService();

      cartService.clearCart();

      // Add and update a test medicine
      final createdMed = await medService.addMedicine(
        const Medicine(
          id: 'med-test-999',
          name: 'Obat Uji Coba 500 mg',
          category: MedicineCategory.obatBebas,
          price: 12000,
          stock: 10,
          imageIcon: 'medication',
          description: 'Deskripsi uji coba',
          indication: 'Indikasi uji coba',
          ingredients: 'Bahan aktif 500 mg',
          dosage: '1x1',
          sideEffects: 'Tidak ada',
          warning: 'Simpan di tempat sejuk',
          keywords: ['uji', 'coba'],
        ),
      );
      expect(medService.getMedicineByIdSync(createdMed.id)?.stock, 10);

      await medService.updateStock(createdMed.id, 8);
      expect(medService.getMedicineByIdSync(createdMed.id)?.stock, 8);

      // Cart add & quantity update
      final addCart = cartService.addToCart(
        medService.getMedicineByIdSync(createdMed.id)!,
        quantity: 2,
      );
      expect(addCart.success, isTrue);
      expect(cartService.totalItemCount, 2);

      final updCart = cartService.updateQuantity(createdMed.id, 3);
      expect(updCart.success, isTrue);
      expect(cartService.subtotal, 36000);

      // Checkout order & stock reduction
      final order = orderService.createOrder(
        userId: 'dev-001',
        items: cartService.items,
        pickupMethod: PickupMethod.delivery,
        paymentMethod: PaymentMethod.bankTransfer,
        deliveryAddress: 'Jl. Merdeka No. 10',
      );
      await medService.reduceStockForOrder(cartService.items);
      cartService.clearCart();

      expect(cartService.isEmpty, isTrue);
      expect(medService.getMedicineByIdSync(createdMed.id)?.stock, 5);
      expect(order.total, 46000);

      // Payment, status, problem report & resolve, serialization
      expect(orderService.updatePaymentStatus(order.id, PaymentStatus.paid),
          isTrue);
      expect(orderService.getOrderById(order.id)?.orderStatus,
          OrderStatus.processing);

      expect(
        orderService.reportProblem(
          order.id,
          category: 'Kemasan Rusak',
          description: 'Kotak penyok',
        ),
        isTrue,
      );
      expect(orderService.resolveProblemReport(order.id), isTrue);
      expect(orderService.getOrderById(order.id)?.problemReport?.status,
          'Selesai Ditangani');

      expect(orderService.confirmReceived(order.id), isTrue);
      expect(orderService.getOrderById(order.id)?.orderStatus,
          OrderStatus.completed);

      final roundTrip = Order.fromMap(order.toMap());
      expect(roundTrip.id, order.id);
      expect(roundTrip.total, order.total);
      expect(roundTrip.problemReport?.status, 'Selesai Ditangani');

      await medService.deleteMedicine(createdMed.id);
      expect(medService.getMedicineByIdSync(createdMed.id), isNull);
    });

    testWidgets(
        'OrdersScreen isolates orders by userId across login/logout while admin sees all',
        (WidgetTester tester) async {
      final auth = AuthService();
      final orderService = OrderService();

      // 1. Login user A & buat pesanan
      final loginA = await tester.runAsync(
        () => auth.login(
          email: 'user@apotekkita.com',
          password: '123456',
        ),
      );
      expect(loginA!.success, isTrue);
      final userAId = auth.currentUser!.id;

      final orderA = orderService.createOrder(
        userId: userAId,
        items: [
          CartItem(
            medicineId: 'med-001',
            medicineName: 'Paracetamol User A',
            genericName: 'Paracetamol',
            price: 5000,
            imageIcon: 'medication',
            unit: 'Strip',
            stock: 50,
            quantity: 2,
          ),
        ],
        pickupMethod: PickupMethod.pickup,
        paymentMethod: PaymentMethod.payAtPharmacy,
      );

      expect(orderService.userOrders.any((o) => o.id == orderA.id), isTrue);

      await tester.pumpWidget(
        const MaterialApp(home: OrdersScreen(isTab: true)),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(orderA.id), findsOneWidget);

      // 2. Logout -> data pesanan dibersihkan
      await tester.runAsync(() => auth.logout());
      expect(orderService.userOrders, isEmpty);
      expect(orderService.orders, isEmpty);

      // 3. Login user B -> pesanan user A TIDAK muncul
      final userBEmail =
          'userb.${DateTime.now().millisecondsSinceEpoch}@apotekkita.com';
      final regB = await tester.runAsync(
        () => auth.register(
          name: 'User B',
          email: userBEmail,
          phone: '081999888777',
          password: 'password123',
        ),
      );
      expect(regB!.success, isTrue);
      expect(orderService.userOrders.any((o) => o.id == orderA.id), isFalse);

      await tester.pumpWidget(
        const MaterialApp(home: OrdersScreen(isTab: true)),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(orderA.id), findsNothing);
      expect(find.text('Belum ada pesanan'), findsOneWidget);

      // 4. Logout lalu login Admin -> semua pesanan (termasuk orderA) muncul
      await tester.runAsync(() => auth.logout());
      final loginAdmin = await tester.runAsync(
        () => auth.login(
          email: 'admin@apotekkita.com',
          password: '123456',
        ),
      );
      expect(loginAdmin!.success, isTrue);
      expect(orderService.orders.any((o) => o.id == orderA.id), isTrue);

      await tester.runAsync(() => auth.logout());
    });
  });

  group('ConsultationService', () {
    test('prescription submission, validation, and consultation chat work',
        () async {
      final consult = ConsultationService();

      final req = await consult.submitPrescription(
        userId: 'dev-001',
        userName: 'User ApoteKita',
        doctorName: 'dr. Test',
        clinicName: 'Klinik Test',
        notes: 'Resep uji',
        requestedMedicineIds: ['med-001'],
      );
      expect(req.status, PrescriptionStatus.pending);

      await consult.validatePrescription(
        id: req.id,
        status: PrescriptionStatus.approved,
        approvedMedicineIds: ['med-001'],
        pharmacistNote: 'Disetujui',
        pharmacistName: 'apt. Siti Rahma, S.Farm.',
      );
      await consult.markPrescriptionOrdered(req.id);

      final updatedReq =
          consult.prescriptions.firstWhere((p) => p.id == req.id);
      expect(updatedReq.status, PrescriptionStatus.approved);
      expect(updatedReq.isOrdered, isTrue);

      final thread = await consult.createThread(
        userId: 'dev-001',
        userName: 'User ApoteKita',
        topic: 'Tanya Dosis',
        firstMessage: 'Halo Apoteker',
      );
      await consult.sendMessage(
        threadId: thread.id,
        senderId: 'staff-apoteker-01',
        senderName: 'apt. Siti Rahma, S.Farm.',
        senderRole: 'apoteker',
        text: 'Halo, silakan diminum sesudah makan.',
      );
      await consult.toggleThreadResolved(thread.id, true);

      final updatedThread = consult.getThreadById(thread.id)!;
      expect(updatedThread.messages.length, 2);
      expect(updatedThread.isResolved, isTrue);

      final threadRoundTrip =
          ConsultationThread.fromMap(updatedThread.toMap());
      expect(threadRoundTrip.messages.length, 2);
    });

    test('repeated login/logout does not duplicate orders or consultation data',
        () async {
      final auth = AuthService();
      final orderService = OrderService();
      final consult = ConsultationService();

      await auth.login(email: 'user@apotekkita.com', password: '123456');
      final initialUserOrdersCount = orderService.userOrders.length;
      final initialPresCount = consult.prescriptions.length;
      final initialThreadsCount = consult.threads.length;

      // Logout -> semua state sesi dibersihkan
      await auth.logout();
      expect(orderService.userOrders, isEmpty);
      expect(orderService.orders, isEmpty);
      expect(consult.prescriptions, isEmpty);
      expect(consult.threads, isEmpty);

      // Login apoteker -> logout -> login user kembali 3x
      for (var i = 0; i < 3; i++) {
        await auth.login(
            email: 'apoteker@apotekkita.com', password: '123456');
        expect(orderService.orders.map((o) => o.id).toSet().length,
            orderService.orders.length);
        expect(consult.threads.map((t) => t.id).toSet().length,
            consult.threads.length);
        await auth.logout();

        await auth.login(email: 'user@apotekkita.com', password: '123456');
        expect(orderService.userOrders.length, initialUserOrdersCount);
        expect(consult.prescriptions.length, initialPresCount);
        expect(consult.threads.length, initialThreadsCount);
        await auth.logout();
      }
    });
  });
}
