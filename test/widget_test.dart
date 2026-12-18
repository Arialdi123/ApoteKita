import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:apotek_kita/data/education_data.dart';
import 'package:apotek_kita/data/interaction_data.dart';
import 'package:apotek_kita/main.dart';
import 'package:apotek_kita/models/cart_item.dart';
import 'package:apotek_kita/models/consultation.dart';
import 'package:apotek_kita/models/medicine.dart';
import 'package:apotek_kita/models/notification.dart';
import 'package:apotek_kita/models/order.dart';
import 'package:apotek_kita/models/user.dart';
import 'package:apotek_kita/app/routes.dart';
import 'package:apotek_kita/screens/admin/admin_content_tab.dart';
import 'package:apotek_kita/screens/admin/admin_dashboard_screen.dart';
import 'package:apotek_kita/screens/apoteker/apoteker_dashboard_screen.dart';
import 'package:apotek_kita/screens/auth/app_intro_screen.dart';
import 'package:apotek_kita/screens/auth/forgot_password_screen.dart';
import 'package:apotek_kita/screens/auth/login_screen.dart';
import 'package:apotek_kita/screens/auth/register_screen.dart';
import 'package:apotek_kita/screens/notifications/notifications_screen.dart';
import 'package:apotek_kita/screens/pegawai/pegawai_dashboard_screen.dart';
import 'package:apotek_kita/screens/user/cart_screen.dart';
import 'package:apotek_kita/screens/user/checkout_screen.dart';
import 'package:apotek_kita/screens/user/education_screen.dart';
import 'package:apotek_kita/screens/user/home_screen.dart';
import 'package:apotek_kita/screens/user/medicine_detail_screen.dart';
import 'package:apotek_kita/screens/user/order_detail_screen.dart';
import 'package:apotek_kita/screens/user/orders_screen.dart';
import 'package:apotek_kita/services/article_service.dart';
import 'package:apotek_kita/services/auth_service.dart';
import 'package:apotek_kita/services/cart_service.dart';
import 'package:apotek_kita/services/consultation_service.dart';
import 'package:apotek_kita/services/interaction_service.dart';
import 'package:apotek_kita/services/medicine_service.dart';
import 'package:apotek_kita/services/notification_service.dart';
import 'package:apotek_kita/services/order_service.dart';
import 'package:apotek_kita/splash_screen.dart';
import 'package:apotek_kita/services/receipt_pdf_service.dart';
import 'package:apotek_kita/utils/allergy_checker.dart';
import 'package:apotek_kita/utils/prescription_image_helper.dart';
import 'package:apotek_kita/widgets/notification_bell_icon.dart';
import 'package:apotek_kita/widgets/order_widgets.dart';
import 'package:apotek_kita/widgets/prescription_image_preview.dart';

void main() {
  testWidgets(
    'ApoteKitaApp renders modern 3-slide AppIntroScreen and enters LoginScreen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      AuthService().reopenIntro();
      await AuthService().logout();
      await tester.pumpWidget(const ApoteKitaApp());
      await tester.pumpAndSettle();

      // Slide 1
      expect(find.byType(AppIntroScreen), findsOneWidget);
      expect(find.text('Selamat Datang di ApoteKita'), findsOneWidget);
      expect(find.text('Lewati'), findsOneWidget);
      expect(find.text('Lanjut'), findsOneWidget);

      // Lanjut ke Slide 2
      await tester.tap(find.byKey(const Key('intro_continue_button')));
      await tester.pumpAndSettle();
      expect(find.text('Cek Obat & Konsultasi Apoteker'), findsOneWidget);

      // Lanjut ke Slide 3
      await tester.tap(find.byKey(const Key('intro_continue_button')));
      await tester.pumpAndSettle();
      expect(find.text('Checkout Mudah & Pengingat Obat'), findsOneWidget);
      expect(find.text('Mulai Sekarang'), findsOneWidget);

      // Masuk ke LoginScreen
      await tester.tap(find.byKey(const Key('intro_continue_button')));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );

  group('AuthService & Multi-Role', () {
    test(
      'login works for all 4 built-in roles and logout clears state',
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
      },
    );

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
      expect(auth.isLoggedIn, isFalse);

      final loginAfterReg = await auth.login(
        email: email,
        password: 'oldpassword',
      );
      expect(loginAfterReg.success, isTrue);

      await auth.updateCurrentUserAllergies(['Sulfa', 'Aspirin']);
      expect(auth.currentUser?.allergies, ['Sulfa', 'Aspirin']);

      final wrongPassword = await auth.changePassword(
        oldPassword: 'wrong-password',
        newPassword: 'newpassword123',
      );
      expect(wrongPassword.success, isFalse);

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
              })
              .catchError((e) {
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
              })
              .catchError((e) {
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
      },
    );
  });

  group('MedicineService, CartService & OrderService', () {
    test(
      'medicine CRUD, cart operations, checkout, and order lifecycle',
      () async {
        final medService = MedicineService();
        final cartService = CartService();
        final orderService = OrderService();

        cartService.clearCart();
        final medicine = MedicineService().getMedicineByIdSync('med-001')!;
        expect(cartService.addToCart(medicine, quantity: 0).success, isFalse);
        expect(cartService.addToCart(medicine, quantity: -1).success, isFalse);
        expect(cartService.isEmpty, isTrue);

        await cartService.setUserAndSync('cart-user-a');
        cartService.addToCart(medicine);
        await cartService.setUserAndSync('cart-user-b');
        expect(cartService.isEmpty, isTrue);
        await cartService.setUserAndSync(null);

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
        expect(
          orderService.updatePaymentStatus(order.id, PaymentStatus.paid),
          isTrue,
        );
        expect(
          orderService.getOrderById(order.id)?.orderStatus,
          OrderStatus.needsProcessing,
        );

        expect(
          orderService.reportProblem(
            order.id,
            category: 'Kemasan Rusak',
            description: 'Kotak penyok',
          ),
          isTrue,
        );
        expect(orderService.resolveProblemReport(order.id), isTrue);
        expect(
          orderService.getOrderById(order.id)?.problemReport?.status,
          'Selesai Ditangani',
        );

        expect(orderService.confirmReceived(order.id), isTrue);
        expect(
          orderService.getOrderById(order.id)?.orderStatus,
          OrderStatus.completed,
        );

        final roundTrip = Order.fromMap(order.toMap());
        expect(roundTrip.id, order.id);
        expect(roundTrip.total, order.total);
        expect(roundTrip.problemReport?.status, 'Selesai Ditangani');

        await medService.deleteMedicine(createdMed.id);
        expect(medService.getMedicineByIdSync(createdMed.id), isNull);
      },
    );

    testWidgets(
      'OrdersScreen isolates orders by userId across login/logout while admin sees all',
      (WidgetTester tester) async {
        final auth = AuthService();
        final orderService = OrderService();

        // 1. Login user A & buat pesanan
        final loginA = await tester.runAsync(
          () => auth.login(email: 'user@apotekkita.com', password: '123456'),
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
        expect(auth.isLoggedIn, isFalse);
        await tester.runAsync(
          () => auth.login(email: userBEmail, password: 'password123'),
        );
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
          () => auth.login(email: 'admin@apotekkita.com', password: '123456'),
        );
        expect(loginAdmin!.success, isTrue);
        expect(orderService.orders.any((o) => o.id == orderA.id), isTrue);

        await tester.runAsync(() => auth.logout());
      },
    );
  });

  group('ConsultationService', () {
    test(
      'prescription submission, validation, and consultation chat work',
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

        final updatedReq = consult.prescriptions.firstWhere(
          (p) => p.id == req.id,
        );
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

        final threadRoundTrip = ConsultationThread.fromMap(
          updatedThread.toMap(),
        );
        expect(threadRoundTrip.messages.length, 2);
      },
    );

    test(
      'repeated login/logout does not duplicate orders or consultation data',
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
            email: 'apoteker@apotekkita.com',
            password: '123456',
          );
          expect(
            orderService.orders.map((o) => o.id).toSet().length,
            orderService.orders.length,
          );
          expect(
            consult.threads.map((t) => t.id).toSet().length,
            consult.threads.length,
          );
          await auth.logout();

          await auth.login(email: 'user@apotekkita.com', password: '123456');
          expect(orderService.userOrders.length, initialUserOrdersCount);
          expect(consult.prescriptions.length, initialPresCount);
          expect(consult.threads.length, initialThreadsCount);
          await auth.logout();
        }
      },
    );
  });

  group('AllergyChecker & Automatic Allergy Warnings', () {
    test(
      'AllergyChecker matches case-insensitively across multiple allergens',
      () {
        final medicineService = MedicineService();
        final paracetamol = medicineService.getMedicineByIdSync('med-001')!;
        final decolgen = medicineService.getMedicineByIdSync('med-005')!;
        final amoxicillin = medicineService.getMedicineByIdSync('med-014')!;
        final vitaminC = medicineService.getMedicineByIdSync('med-002')!;

        // User alergi paracetamol & penisilin (case-insensitive)
        final allergies = ['PARACETAMOL', 'penisilin'];

        expect(
          AllergyChecker.findMatchingAllergensForMedicine(
            paracetamol,
            allergies,
          ),
          ['PARACETAMOL'],
        );
        expect(
          AllergyChecker.findMatchingAllergensForMedicine(decolgen, allergies),
          ['PARACETAMOL'],
        );
        expect(
          AllergyChecker.findMatchingAllergensForMedicine(
            amoxicillin,
            allergies,
          ),
          ['penisilin'],
        );
        expect(
          AllergyChecker.findMatchingAllergensForMedicine(vitaminC, allergies),
          isEmpty,
        );

        // User tanpa alergi tidak mendapat kecocokan
        expect(
          AllergyChecker.findMatchingAllergensForMedicine(paracetamol, const [
            '',
            '  ',
          ]),
          isEmpty,
        );

        // Cek keranjang dengan lookup Medicine
        final cartMatches = AllergyChecker.checkCart(
          [
            CartItem.fromMedicine(decolgen, quantity: 1),
            CartItem.fromMedicine(amoxicillin, quantity: 1),
            CartItem.fromMedicine(vitaminC, quantity: 1),
          ],
          allergies,
          medicineLookup: medicineService.getMedicineByIdSync,
        );
        expect(cartMatches.length, 2);
        expect(AllergyChecker.uniqueMatchedAllergens(cartMatches), [
          'PARACETAMOL',
          'penisilin',
        ]);
      },
    );

    testWidgets(
      'MedicineDetailScreen shows allergy banner only when medicine matches user allergies',
      (WidgetTester tester) async {
        final auth = AuthService();
        await tester.runAsync(() async {
          await auth.login(email: 'user@apotekkita.com', password: '123456');
          await auth.updateCurrentUserAllergies(['paracetamol']);
        });

        await tester.pumpWidget(
          const MaterialApp(home: MedicineDetailScreen(medicineId: 'med-001')),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        expect(find.text('Peringatan Alergi'), findsOneWidget);
        expect(find.textContaining('paracetamol'), findsWidgets);

        // Hapus alergi -> banner hilang
        await tester.runAsync(() => auth.updateCurrentUserAllergies(const []));
        await tester.pump();
        expect(find.text('Peringatan Alergi'), findsNothing);

        await tester.runAsync(() => auth.logout());
      },
    );

    testWidgets(
      'CartScreen highlights allergenic items and CheckoutScreen asks confirmation',
      (WidgetTester tester) async {
        final auth = AuthService();
        final cart = CartService();
        final medService = MedicineService();
        final decolgen = medService.getMedicineByIdSync('med-005')!;

        await tester.runAsync(() async {
          await auth.login(email: 'user@apotekkita.com', password: '123456');
          await auth.updateCurrentUserAllergies(['paracetamol']);
          cart.clearCart();
          cart.addToCart(decolgen);
        });

        // 1. Cek CartScreen menampilkan peringatan alergi
        await tester.pumpWidget(const MaterialApp(home: CartScreen()));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.warning_amber_rounded), findsWidgets);
        expect(find.text('Alergi: paracetamol'), findsOneWidget);

        // 2. Cek CheckoutScreen memunculkan dialog konfirmasi
        await tester.pumpWidget(const MaterialApp(home: CheckoutScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Konfirmasi Pesanan'));
        await tester.pumpAndSettle();

        expect(
          find.text('Anda tercatat alergi terhadap paracetamol. Tetap lanjut?'),
          findsOneWidget,
        );

        // Tutup dialog
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();

        // 3. Tanpa alergi -> tidak muncul dialog alergi
        await tester.runAsync(() => auth.updateCurrentUserAllergies(const []));
        await tester.pump();

        await tester.tap(find.text('Konfirmasi Pesanan'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Anda tercatat alergi terhadap'),
          findsNothing,
        );
        expect(
          find.text(
            'Pastikan rincian pesanan Anda sudah sesuai sebelum melanjutkan.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Kembali'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Pengiriman ke Alamat'));
        await tester.tap(find.text('Pengiriman ke Alamat'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Konfirmasi Pesanan'));
        await tester.pumpAndSettle();
        expect(find.text('Alamat pengiriman wajib diisi.'), findsOneWidget);

        await tester.enterText(
          find.byType(TextFormField),
          'Jl. Merdeka No. 10',
        );
        await tester.tap(find.text('Konfirmasi Pesanan'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Pastikan rincian pesanan Anda sudah sesuai sebelum melanjutkan.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Kembali'));
        await tester.pumpAndSettle();

        await tester.runAsync(() async {
          cart.clearCart();
          await auth.logout();
        });
      },
    );
  });

  group('Articles, Drug Interactions & Cart Auto-Check', () {
    test(
      'ArticleService & InteractionService preserve seeded data and support CRUD',
      () async {
        final articleService = ArticleService();
        final interactionService = InteractionService();

        // Data lama (fallback lokal) tetap tersedia
        expect(articleService.articles.length, greaterThanOrEqualTo(8));
        expect(interactionService.interactions.length, greaterThanOrEqualTo(8));

        // Round-trip serialization
        final artSample = articleService.articles.first;
        final artFromMap = EducationArticle.fromMap(
          artSample.toMap(),
          docId: artSample.id,
        );
        expect(artFromMap.title, artSample.title);
        expect(artFromMap.category, artSample.category);

        final intSample = interactionService.interactions.first;
        final intFromMap = DrugInteraction.fromMap(
          intSample.toMap(),
          docId: intSample.resolvedId,
        );
        expect(intFromMap.medicine1Id, intSample.medicine1Id);
        expect(intFromMap.level, intSample.level);
        expect(InteractionLevelX.fromKey('berat'), InteractionLevel.severe);
        expect(InteractionLevel.severe.severityLabel, 'Berat');

        // CRUD Artikel
        final addedArt = await articleService.addArticle(
          const EducationArticle(
            id: '',
            title: 'Artikel Uji Admin',
            category: 'Panduan Obat',
            summary: 'Ringkasan uji',
            content: 'Konten lengkap uji',
            datePublished: '9 Desember 2026',
            iconName: 'medication',
          ),
        );
        expect(
          articleService.getArticleByIdSync(addedArt.id)?.title,
          'Artikel Uji Admin',
        );
        await articleService.updateArticle(
          addedArt.copyWith(title: 'Artikel Uji Admin Edited'),
        );
        expect(
          articleService.getArticleByIdSync(addedArt.id)?.title,
          'Artikel Uji Admin Edited',
        );
        await articleService.deleteArticle(addedArt.id);
        expect(articleService.getArticleByIdSync(addedArt.id), isNull);

        // CRUD Interaksi
        final addedInt = await interactionService.addInteraction(
          const DrugInteraction(
            id: 'int-test-severe',
            medicine1Id: 'med-007',
            medicine2Id: 'med-014',
            level: InteractionLevel.severe,
            description: 'Simulasi interaksi berat',
            recommendation: 'Hindari penggunaan bersamaan',
          ),
        );
        expect(
          interactionService.findInteraction('med-014', 'med-007')?.level,
          InteractionLevel.severe,
        );
        await interactionService.updateInteraction(
          addedInt.copyWith(level: InteractionLevel.caution),
        );
        expect(
          interactionService.findInteraction('med-007', 'med-014')?.level,
          InteractionLevel.caution,
        );
        await interactionService.deleteInteraction(addedInt.resolvedId);
        expect(
          interactionService.findInteraction('med-007', 'med-014'),
          isNull,
        );
      },
    );

    testWidgets(
      'Admin adds article in AdminContentTab and it appears in user EducationScreen',
      (WidgetTester tester) async {
        final articleService = ArticleService();

        // Render EducationScreen user terlebih dahulu
        await tester.pumpWidget(const MaterialApp(home: EducationScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Tips Baru Dari Admin'), findsNothing);

        // Admin menambah artikel
        final created = await tester.runAsync(
          () => articleService.addArticle(
            const EducationArticle(
              id: '',
              title: 'Tips Baru Dari Admin',
              category: 'Panduan Obat',
              summary: 'Artikel baru untuk user.',
              content: 'Isi artikel baru.',
              datePublished: '9 Desember 2026',
              iconName: 'medication',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Artikel langsung muncul di layar Edukasi user
        expect(find.text('Tips Baru Dari Admin'), findsOneWidget);

        // Render AdminContentTab untuk memastikan tab Artikel & Interaksi tampil
        await tester.pumpWidget(const MaterialApp(home: AdminContentTab()));
        await tester.pumpAndSettle();
        expect(find.text('Artikel Edukasi'), findsOneWidget);
        expect(find.text('Interaksi Obat'), findsOneWidget);
        expect(find.text('Tips Baru Dari Admin'), findsOneWidget);

        await tester.runAsync(() => articleService.deleteArticle(created!.id));
      },
    );

    testWidgets(
      'CartScreen automatically detects and warns on drug interactions (ringan/sedang/berat)',
      (WidgetTester tester) async {
        final auth = AuthService();
        final cart = CartService();
        final medService = MedicineService();
        final interactionService = InteractionService();

        final paracetamol = medService.getMedicineByIdSync('med-001')!;
        final ibuprofen = medService.getMedicineByIdSync('med-002')!;
        final bodrex = medService.getMedicineByIdSync('med-020')!;
        final vitC = medService.getMedicineByIdSync('med-007')!;

        await tester.runAsync(() async {
          await auth.login(email: 'user@apotekkita.com', password: '123456');
          await auth.updateCurrentUserAllergies(const []);
          cart.clearCart();
          // Tambahkan 2 obat berinteraksi:
          // med-001 + med-020 (Sedang) & med-001 + med-002 (Ringan)
          // serta med-007 (tidak berinteraksi dengan med-001 -> tidak tampil)
          cart.addToCart(paracetamol);
          cart.addToCart(bodrex);
          cart.addToCart(ibuprofen);
          cart.addToCart(vitC);
        });

        // Tambahkan juga interaksi berat sementara agar ketiga tingkat teruji
        final severeRule = await tester.runAsync(
          () => interactionService.addInteraction(
            const DrugInteraction(
              id: 'int-test-cart-severe',
              medicine1Id: 'med-002',
              medicine2Id: 'med-020',
              level: InteractionLevel.severe,
              description: 'Kombinasi uji interaksi berat.',
              recommendation: 'Jangan dikombinasikan.',
            ),
          ),
        );

        await tester.pumpWidget(const MaterialApp(home: CartScreen()));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Peringatan Interaksi Obat (3)'),
          findsOneWidget,
        );
        expect(find.text('Tingkat: Berat'), findsOneWidget);
        expect(find.text('Tingkat: Sedang'), findsOneWidget);
        expect(find.text('Tingkat: Ringan'), findsOneWidget);

        await tester.runAsync(() async {
          await interactionService.deleteInteraction(severeRule!.resolvedId);
          cart.clearCart();
          await auth.logout();
        });
      },
    );
  });

  group('Receipt PDF Generation & UI Buttons', () {
    test(
      'ReceiptPdfService formats Indonesian date and embeds exact order totals',
      () async {
        final order = Order(
          id: 'ORD-TEST-PDF-01',
          userId: 'dev-001',
          items: [
            CartItem(
              medicineId: 'med-001',
              medicineName: 'Paracetamol 500 mg',
              genericName: 'Paracetamol',
              price: 15000,
              imageIcon: 'pill',
              unit: 'Strip @10 Tablet',
              stock: 50,
              quantity: 2,
            ),
          ],
          subtotal: 30000,
          shippingCost: 10000,
          total: 40000,
          pickupMethod: PickupMethod.delivery,
          deliveryAddress: 'Jl. Kesehatan No. 10, Medan',
          paymentMethod: PaymentMethod.bankTransfer,
          paymentStatus: PaymentStatus.paid,
          orderStatus: OrderStatus.completed,
          createdAt: DateTime(2026, 12, 9, 22, 10),
        );

        expect(
          ReceiptPdfService.formatIndonesianDateTime(order.createdAt),
          '9 Desember 2026, 22:10 WIB',
        );

        final bytes = await ReceiptPdfService.buildReceiptPdfBytes(
          order,
          customerName: 'Jordan Michael',
          loadAssetLogo: false,
          compress: false,
        );

        expect(bytes.length, greaterThan(500));
        final pdfText = utf8.decode(bytes, allowMalformed: true);
        expect(pdfText.startsWith('%PDF-'), isTrue);
        // Hapus pembungkus kerning array PDF agar frasa utuh dapat dicek langsung
        final normalizedPdfText = pdfText.replaceAll(
          RegExp(r'\)-?\d+(?:\.\d+)?\('),
          '',
        );
        expect(normalizedPdfText.contains('ORD-TEST-PDF-01'), isTrue);
        expect(normalizedPdfText.contains('Desember'), isTrue);
        expect(normalizedPdfText.contains('2026'), isTrue);
        expect(normalizedPdfText.contains('Jordan'), isTrue);
        expect(normalizedPdfText.contains('Michael'), isTrue);
        expect(normalizedPdfText.contains('Paracetamol'), isTrue);
        expect(normalizedPdfText.contains(formatRupiah(30000)), isTrue);
        expect(normalizedPdfText.contains(formatRupiah(10000)), isTrue);
        expect(normalizedPdfText.contains(formatRupiah(order.total)), isTrue);
        expect(normalizedPdfText.contains('Transfer'), isTrue);
        expect(normalizedPdfText.contains('Lunas'), isTrue);
      },
    );

    testWidgets(
      'Unduh Struk button appears on OrderDetailScreen for user and staff',
      (WidgetTester tester) async {
        final auth = AuthService();
        final orderService = OrderService();

        await tester.runAsync(() async {
          await auth.login(email: 'user@apotekkita.com', password: '123456');
        });

        final targetOrder = orderService.userOrders.first;

        // 1. User OrderDetailScreen menampilkan tombol Unduh Struk & total yang sama
        await tester.pumpWidget(
          MaterialApp(home: OrderDetailScreen(orderId: targetOrder.id)),
        );
        await tester.pumpAndSettle();

        expect(
          find.widgetWithText(OutlinedButton, 'Unduh Struk'),
          findsOneWidget,
        );
        expect(find.text(formatRupiah(targetOrder.total)), findsWidgets);

        // 2. Staf (Pegawai) membuka OrderDetailScreen -> tombol Unduh Struk tampil
        await tester.runAsync(() async {
          await auth.logout();
          await auth.login(email: 'pegawai@apotekkita.com', password: '123456');
        });

        await tester.pumpWidget(
          MaterialApp(home: OrderDetailScreen(orderId: targetOrder.id)),
        );
        await tester.pumpAndSettle();

        expect(
          find.widgetWithText(OutlinedButton, 'Unduh Struk'),
          findsOneWidget,
        );
        expect(find.text(formatRupiah(targetOrder.total)), findsWidgets);

        // 3. Staf (Admin) melihat tombol compact Unduh Struk pada kartu transaksi
        await tester.runAsync(() async {
          await auth.logout();
          await auth.login(email: 'admin@apotekkita.com', password: '123456');
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: DownloadReceiptButton(order: targetOrder, compact: true),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Unduh Struk'), findsOneWidget);

        await tester.runAsync(() => auth.logout());
      },
    );
  });

  group('In-App Notification System', () {
    test(
      'Automatic notifications trigger on order status, prescription, chat reply, and low stock',
      () async {
        final auth = AuthService();
        final orderService = OrderService();
        final consultService = ConsultationService();
        final medService = MedicineService();
        final notifService = NotificationService();

        await auth.login(email: 'user@apotekkita.com', password: '123456');
        final initialUserNotifs = notifService.notifications.length;

        // 1. Order status berubah -> notifikasi untuk user pemilik order
        final userOrder = orderService.userOrders.first;
        orderService.updateOrderStatus(userOrder.id, OrderStatus.ready);
        await Future.delayed(Duration.zero);

        expect(notifService.notifications.length, initialUserNotifs + 1);
        final orderNotif = notifService.notifications.first;
        expect(orderNotif.type, NotificationTypes.order);
        expect(orderNotif.referenceId, userOrder.id);
        expect(orderNotif.userId, 'dev-001');
        expect(orderNotif.isRead, isFalse);

        // 2. Resep divalidasi apoteker -> notifikasi untuk pemilik resep
        final pres = await consultService.submitPrescription(
          userId: 'dev-001',
          userName: 'User ApoteKita',
          doctorName: 'dr. Test Notif',
          clinicName: 'Klinik ApoteKita',
          notes: 'Mohon dicek',
          requestedMedicineIds: ['med-001'],
        );
        await consultService.validatePrescription(
          id: pres.id,
          status: PrescriptionStatus.approved,
          approvedMedicineIds: ['med-001'],
          pharmacistNote: 'Resep sesuai',
          pharmacistName: 'apt. Siti Rahma, S.Farm.',
        );
        await Future.delayed(Duration.zero);

        final presNotifs = notifService.notifications
            .where((n) => n.type == NotificationTypes.prescription)
            .toList();
        expect(presNotifs, isNotEmpty);
        expect(presNotifs.first.title, 'Resep Disetujui');

        // 3. Apoteker membalas chat -> notifikasi untuk user pemilik thread
        final thread = await consultService.createThread(
          userId: 'dev-001',
          userName: 'User ApoteKita',
          topic: 'Dosis Anak',
          firstMessage: 'Dok, dosisnya berapa?',
        );
        await consultService.sendMessage(
          threadId: thread.id,
          senderId: 'staff-apoteker-01',
          senderName: 'apt. Siti Rahma, S.Farm.',
          senderRole: 'apoteker',
          text: 'Minum 3x sehari setelah makan.',
        );
        await Future.delayed(Duration.zero);

        final chatNotifs = notifService.notifications
            .where((n) => n.type == NotificationTypes.chat)
            .toList();
        expect(chatNotifs, isNotEmpty);
        expect(chatNotifs.first.referenceId, thread.id);

        // Round-trip serialization
        final roundTrip = AppNotification.fromMap(
          orderNotif.toMap(),
          docId: orderNotif.id,
        );
        expect(roundTrip.id, orderNotif.id);
        expect(roundTrip.title, orderNotif.title);
        expect(roundTrip.type, NotificationTypes.order);

        // 4. Stok obat menipis (<= 20) -> notifikasi dikirim ke admin & pegawai
        final targetMed = medService.getMedicineByIdSync('med-001')!;
        final originalStock = targetMed.stock;
        await medService.updateStock(targetMed.id, 5);
        await Future.delayed(Duration.zero);

        await auth.logout();
        expect(notifService.notifications, isEmpty);

        await auth.login(email: 'admin@apotekkita.com', password: '123456');
        expect(
          notifService.notifications.any(
            (n) =>
                n.type == NotificationTypes.lowStock &&
                n.referenceId == targetMed.id,
          ),
          isTrue,
        );
        await auth.logout();

        await auth.login(email: 'pegawai@apotekkita.com', password: '123456');
        expect(
          notifService.notifications.any(
            (n) =>
                n.type == NotificationTypes.lowStock &&
                n.referenceId == targetMed.id,
          ),
          isTrue,
        );

        // Kembalikan stok awal
        await medService.updateStock(targetMed.id, originalStock);
        await auth.logout();
      },
    );

    testWidgets(
      'Badge increments on order status change and tapping notification marks read & opens OrderDetailScreen',
      (WidgetTester tester) async {
        final auth = AuthService();
        final orderService = OrderService();
        final notifService = NotificationService();

        await tester.runAsync(() async {
          await auth.login(email: 'user@apotekkita.com', password: '123456');
          await notifService.markAllAsRead();
        });

        final targetOrder = orderService.userOrders.first;

        await tester.pumpWidget(
          MaterialApp(
            routes: {
              AppRoutes.notifications: (_) => const NotificationsScreen(),
              AppRoutes.orderDetail: (_) => const OrderDetailScreen(),
            },
            home: Scaffold(
              appBar: AppBar(
                title: const Text('Home Test'),
                actions: const [NotificationBellIcon()],
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final initialUnread = notifService.unreadCount;
        expect(initialUnread, 0);

        // Simulasi pegawai mengubah status pesanan -> badge bertambah real-time
        await tester.runAsync(() async {
          orderService.updateOrderStatus(targetOrder.id, OrderStatus.shipping);
          await Future.delayed(Duration.zero);
        });
        await tester.pumpAndSettle();

        expect(notifService.unreadCount, 1);
        expect(find.text('1'), findsOneWidget);

        // Tap lonceng -> buka NotificationsScreen
        await tester.tap(find.byIcon(Icons.notifications_rounded));
        await tester.pumpAndSettle();

        expect(find.text('Status Pesanan Diperbarui'), findsWidgets);

        // Tap notifikasi -> tandai dibaca & buka OrderDetailScreen pesanan yang benar
        await tester.tap(find.text('Status Pesanan Diperbarui').first);
        await tester.pumpAndSettle();

        expect(notifService.unreadCount, 0);
        expect(find.byType(OrderDetailScreen), findsOneWidget);
        expect(find.text(targetOrder.id), findsWidgets);

        await tester.runAsync(() => auth.logout());
      },
    );
  });

  group('Prescription Photo Upload, Compression & Zoom Preview', () {
    test(
      'PrescriptionImageHelper resizes to <=800px, compresses to JPEG base64 <500KB, and rejects oversized files',
      () {
        // Buat gambar PNG 1600x1200 sebagai simulasi foto kamera besar
        final largeImg = img.Image(width: 1600, height: 1200);
        img.fill(largeImg, color: img.ColorRgb8(245, 250, 248));
        final rawPng = Uint8List.fromList(img.encodePng(largeImg));

        final processed = PrescriptionImageHelper.processRawBytes(rawPng);
        expect(processed.width, 800);
        expect(processed.height, 600);
        expect(
          processed.base64Data.length,
          lessThan(PrescriptionImageHelper.maxFirestorePayloadBytes),
        );
        expect(
          PrescriptionImageHelper.tryDecodeBase64(processed.base64Data),
          isNotNull,
        );

        // Simulasi file input terlalu besar ditolak dengan pesan jelas
        final oversizedBytes = Uint8List(1024);
        expect(
          () => PrescriptionImageHelper.processRawBytes(
            oversizedBytes,
            maxRawBytes: 512,
          ),
          throwsA(
            predicate<PrescriptionImageValidationException>(
              (e) => e.message.contains('terlalu besar'),
            ),
          ),
        );

        // Simulasi hasil kompresi melebihi batas payload Firestore ditolak
        expect(
          () => PrescriptionImageHelper.processRawBytes(
            rawPng,
            maxPayloadBytes: 100,
          ),
          throwsA(
            predicate<PrescriptionImageValidationException>(
              (e) => e.message.contains('melebihi batas'),
            ),
          ),
        );

        // Round-trip model PrescriptionRequest dengan imageBase64
        final req = PrescriptionRequest(
          id: 'RSP-IMG-01',
          userId: 'dev-001',
          userName: 'User Test',
          doctorName: 'dr. Budi',
          clinicName: 'Klinik Sehat',
          notes: 'Resep dengan foto',
          requestedMedicineIds: const ['med-001'],
          createdAt: DateTime(2026, 12, 9),
          imageBase64: processed.base64Data,
        );
        expect(req.hasImage, isTrue);
        final roundTrip = PrescriptionRequest.fromMap(req.toMap());
        expect(roundTrip.imageBase64, processed.base64Data);
        expect(roundTrip.hasImage, isTrue);
      },
    );

    testWidgets(
      'Prescription photo submitted by user renders and zooms in apoteker preview',
      (WidgetTester tester) async {
        final auth = AuthService();
        final consultService = ConsultationService();

        // Buat foto kecil terkompresi
        final sampleImg = img.Image(width: 400, height: 300);
        img.fill(sampleImg, color: img.ColorRgb8(230, 245, 240));
        final processed = PrescriptionImageHelper.processRawBytes(
          Uint8List.fromList(img.encodePng(sampleImg)),
        );

        await tester.runAsync(() async {
          await auth.login(email: 'user@apotekkita.com', password: '123456');
          await consultService.submitPrescription(
            userId: 'dev-001',
            userName: 'User ApoteKita',
            doctorName: 'dr. Foto Test',
            clinicName: 'Klinik Test',
            notes: 'Ada foto resep',
            requestedMedicineIds: const ['med-001'],
            imageBase64: processed.base64Data,
          );
          await auth.logout();
          await auth.login(
            email: 'apoteker@apotekkita.com',
            password: '123456',
          );
        });

        final reqWithPhoto = consultService.prescriptions.firstWhere(
          (p) => p.doctorName == 'dr. Foto Test',
        );
        expect(reqWithPhoto.imageBase64, processed.base64Data);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PrescriptionImagePreview(
                imageBase64: reqWithPhoto.imageBase64,
                title: 'Resep ${reqWithPhoto.id}',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Image), findsOneWidget);
        expect(find.text('Perbesar Foto'), findsOneWidget);

        // Ketuk foto -> buka viewer zoomable (InteractiveViewer)
        await tester.tap(find.text('Perbesar Foto'));
        await tester.pumpAndSettle();

        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(find.byIcon(Icons.close_rounded), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsNothing);

        await tester.runAsync(() => auth.logout());
      },
    );
  });

  group('Trial & Error Regression & Narrow Viewport Stress Tests', () {
    test(
      'Transparent PNG flattens to white background and PDF text sanitizes Unicode',
      () {
        // 1. PNG transparan (alpha 0) tidak boleh menjadi hitam saat dikompres ke JPEG
        final transparentPng = img.Image(
          width: 200,
          height: 200,
          numChannels: 4,
        );
        img.fill(transparentPng, color: img.ColorRgba8(0, 0, 0, 0));
        final processed = PrescriptionImageHelper.processRawBytes(
          Uint8List.fromList(img.encodePng(transparentPng)),
        );
        final decodedJpg = img.decodeJpg(processed.bytes)!;
        final centerPixel = decodedJpg.getPixel(100, 100);
        expect(centerPixel.r.toInt(), greaterThan(240));
        expect(centerPixel.g.toInt(), greaterThan(240));
        expect(centerPixel.b.toInt(), greaterThan(240));

        // 2. Sanitasi karakter non-ASCII untuk PDF Helvetica
        expect(
          ReceiptPdfService.sanitizePdfText(
            'Dosis 1\u20132 tablet \u2022 pagi',
          ),
          'Dosis 1-2 tablet - pagi',
        );
      },
    );

    testWidgets(
      'Staff dashboards render cleanly at 360x640 narrow mobile viewport across all tabs',
      (WidgetTester tester) async {
        final auth = AuthService();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // 1. Admin Dashboard (Laporan -> Transaksi -> Konten)
        await tester.runAsync(
          () => auth.login(email: 'admin@apotekkita.com', password: '123456'),
        );
        await tester.pumpWidget(
          const MaterialApp(home: AdminDashboardScreen()),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NotificationBellIcon), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Transaksi'));
        await tester.pumpAndSettle();
        expect(find.text('Unduh Struk'), findsWidgets);

        await tester.tap(find.bySemanticsLabel('Konten'));
        await tester.pumpAndSettle();
        expect(find.text('Artikel Edukasi'), findsOneWidget);
        expect(find.text('Interaksi Obat'), findsOneWidget);
        await tester.runAsync(() => auth.logout());

        // 2. Pegawai Dashboard (Beranda -> Pesanan)
        await tester.runAsync(
          () => auth.login(email: 'pegawai@apotekkita.com', password: '123456'),
        );
        await tester.pumpWidget(
          const MaterialApp(home: PegawaiDashboardScreen()),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NotificationBellIcon), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Pesanan'));
        await tester.pumpAndSettle();
        expect(find.text('Unduh Struk'), findsWidgets);
        await tester.runAsync(() => auth.logout());

        // 3. Apoteker Dashboard (Beranda -> Resep & Chat -> Pesanan & Stok)
        await tester.runAsync(
          () =>
              auth.login(email: 'apoteker@apotekkita.com', password: '123456'),
        );
        await tester.pumpWidget(
          const MaterialApp(home: ApotekerDashboardScreen()),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NotificationBellIcon), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Resep & Chat'));
        await tester.pumpAndSettle();
        expect(find.text('Periksa & Validasi Resep'), findsWidgets);

        await tester.tap(find.bySemanticsLabel('Pesanan & Stok'));
        await tester.pumpAndSettle();
        expect(find.text('Unduh Struk'), findsWidgets);
        await tester.runAsync(() => auth.logout());
      },
    );
  });

  group('Priority 1 Fixes: Orders Flow, Filters & Deactivated User Guard', () {
    testWidgets(
      'OrdersScreen filters include needsProcessing, waitingConfirmation, and reported statuses',
      (WidgetTester tester) async {
        final auth = AuthService();
        final orderService = OrderService();
        final med = MedicineService().getMedicineByIdSync('med-001')!;

        await tester.runAsync(
          () => auth.login(email: 'user@apotekkita.com', password: '123456'),
        );

        final codOrder = await tester.runAsync(
          () => orderService.createOrderAtomic(
            userId: 'dev-001',
            items: [CartItem.fromMedicine(med, quantity: 1)],
            pickupMethod: PickupMethod.pickup,
            paymentMethod: PaymentMethod.cod,
          ),
        );
        expect(codOrder!.orderStatus, OrderStatus.needsProcessing);

        final proofOrder = await tester.runAsync(
          () => orderService.createOrderAtomic(
            userId: 'dev-001',
            items: [CartItem.fromMedicine(med, quantity: 1)],
            pickupMethod: PickupMethod.pickup,
            paymentMethod: PaymentMethod.qris,
          ),
        );
        orderService.uploadPaymentProof(proofOrder!.id, proofBase64: 'AA==');
        expect(proofOrder.orderStatus, OrderStatus.waitingConfirmation);

        final problemOrder = await tester.runAsync(
          () => orderService.createOrderAtomic(
            userId: 'dev-001',
            items: [CartItem.fromMedicine(med, quantity: 1)],
            pickupMethod: PickupMethod.pickup,
            paymentMethod: PaymentMethod.bankTransfer,
          ),
        );
        orderService.reportProblem(
          problemOrder!.id,
          category: 'Obat Kurang',
          description: 'Uji laporan',
        );
        expect(problemOrder.orderStatus, OrderStatus.reported);

        await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
        await tester.pumpAndSettle();

        // 1. Filter 'Diproses' menampilkan needsProcessing
        await tester.tap(find.text('Diproses'));
        await tester.pumpAndSettle();
        expect(find.text(codOrder.id), findsOneWidget);

        // 2. Filter 'Menunggu Bayar' menampilkan waitingConfirmation
        await tester.tap(find.text('Menunggu Bayar'));
        await tester.pumpAndSettle();
        expect(find.text(proofOrder.id), findsOneWidget);

        // 3. Filter 'Bermasalah' menampilkan reported (geser bar filter ke kanan dulu)
        await tester.drag(find.byType(ListView).first, const Offset(-300, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bermasalah'));
        await tester.pumpAndSettle();
        expect(find.text(problemOrder.id), findsOneWidget);

        await tester.runAsync(() => auth.logout());
      },
    );

    testWidgets(
      'PegawaiDashboardScreen can process needsProcessing orders through completion',
      (WidgetTester tester) async {
        final auth = AuthService();
        final orderService = OrderService();
        final med = MedicineService().getMedicineByIdSync('med-001')!;

        await tester.runAsync(
          () => auth.login(email: 'user@apotekkita.com', password: '123456'),
        );
        final codOrder = await tester.runAsync(
          () => orderService.createOrderAtomic(
            userId: 'dev-001',
            items: [CartItem.fromMedicine(med, quantity: 1)],
            pickupMethod: PickupMethod.pickup,
            paymentMethod: PaymentMethod.cod,
          ),
        );
        expect(codOrder!.orderStatus, OrderStatus.needsProcessing);
        await tester.runAsync(() => auth.logout());

        await tester.runAsync(
          () => auth.login(email: 'pegawai@apotekkita.com', password: '123456'),
        );

        await tester.pumpWidget(
          const MaterialApp(home: PegawaiDashboardScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.bySemanticsLabel('Pesanan'));
        await tester.pumpAndSettle();

        // Buka filter Diproses (menampung needsProcessing + processing)
        await tester.tap(find.text('Diproses'));
        await tester.pumpAndSettle();
        expect(find.text(codOrder.id), findsOneWidget);
        expect(find.text('Proses Pesanan'), findsWidgets);
        expect(find.text('Siap Diambil'), findsWidgets);

        // Tap Proses Pesanan pada order terbaru (urutan paling atas)
        await tester.tap(find.text('Proses Pesanan').first);
        await tester.pumpAndSettle();
        expect(
          orderService.getOrderById(codOrder.id)?.orderStatus,
          OrderStatus.processing,
        );

        await tester.runAsync(() => auth.logout());
      },
    );

    test(
      'Deactivated user cannot log in and active user profile retains address',
      () async {
        final auth = AuthService();
        final reg = await auth.register(
          name: 'Akun Uji Aktif',
          email: 'uji_active_guard@apotekkita.com',
          phone: '081234567899',
          password: 'password123',
        );
        expect(reg.success, isTrue);
        expect(auth.isLoggedIn, isFalse);
        final loginRes = await auth.login(
          email: 'uji_active_guard@apotekkita.com',
          password: 'password123',
        );
        expect(loginRes.success, isTrue);
        final userId = reg.user!.id;

        await auth.updateCurrentUserProfile(
          name: 'Akun Uji Aktif',
          phone: '081234567899',
          address: 'Jl. Diponegoro No. 5',
        );
        expect(auth.currentUser?.address, 'Jl. Diponegoro No. 5');
        await auth.logout();

        // Admin menonaktifkan user
        await auth.login(email: 'admin@apotekkita.com', password: '123456');
        final toggledOff = await auth.toggleUserActive(userId, false);
        expect(toggledOff, isTrue);
        await auth.logout();

        // User nonaktif gagal login
        final blocked = await auth.login(
          email: 'uji_active_guard@apotekkita.com',
          password: 'password123',
        );
        expect(blocked.success, isFalse);
        expect(blocked.message, contains('dinonaktifkan'));

        // Admin mengaktifkan kembali -> bisa login & alamat tetap tersimpan
        await auth.login(email: 'admin@apotekkita.com', password: '123456');
        await auth.toggleUserActive(userId, true);
        await auth.logout();

        final allowed = await auth.login(
          email: 'uji_active_guard@apotekkita.com',
          password: 'password123',
        );
        expect(allowed.success, isTrue);
        expect(allowed.user?.address, 'Jl. Diponegoro No. 5');
        await auth.logout();

        // Bersihkan akun uji
        await auth.login(email: 'admin@apotekkita.com', password: '123456');
        await auth.deleteManagedUser(userId);
        await auth.logout();
      },
    );
  });

  group('Priority 2 Fixes: Narrow 360x640 Layout & Material ListTile', () {
    testWidgets(
      'HomeScreen, OrdersScreen, OrderDetailScreen, Admin Pengguna, and Apoteker Chat render cleanly at 360x640',
      (WidgetTester tester) async {
        final auth = AuthService();
        final orderService = OrderService();
        final med = MedicineService().getMedicineByIdSync('med-001')!;

        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(
          () => auth.login(email: 'user@apotekkita.com', password: '123456'),
        );

        final order = await tester.runAsync(
          () => orderService.createOrderAtomic(
            userId: 'dev-001',
            items: [CartItem.fromMedicine(med, quantity: 1)],
            pickupMethod: PickupMethod.delivery,
            deliveryAddress: 'Jl. Uji Sempit No. 360, Medan',
            paymentMethod: PaymentMethod.qris,
          ),
        );
        final validPngBase64 = base64Encode(
          img.encodePng(img.Image(width: 4, height: 4)),
        );
        orderService.uploadPaymentProof(order!.id, proofBase64: validPngBase64);

        // 1. HomeScreen + tab Profil (cek _buildSectionTitle & Material ListTile)
        await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Profil'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Profil & Alamat'), findsOneWidget);

        // 2. OrdersScreen + OrderCard pada 360px
        await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
        await tester.pumpAndSettle();
        expect(find.text(order.id), findsWidgets);

        // 3. OrderDetailScreen pada 360px (status 'Menunggu Konfirmasi' + Laporan Masalah)
        orderService.reportProblem(
          order.id,
          category: 'Barang tidak sesuai',
          description: 'barang salah',
        );
        await tester.pumpWidget(
          MaterialApp(home: OrderDetailScreen(orderId: order.id)),
        );
        await tester.pumpAndSettle();
        expect(find.text(order.id), findsWidgets);
        expect(
          find.text('Laporan Masalah (Barang tidak sesuai)'),
          findsOneWidget,
        );
        await tester.runAsync(() => auth.logout());

        // 4. AdminDashboardScreen tab Pengguna pada 360px
        await tester.runAsync(
          () => auth.login(email: 'admin@apotekkita.com', password: '123456'),
        );
        await tester.pumpWidget(
          const MaterialApp(home: AdminDashboardScreen()),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Pengguna'));
        await tester.pumpAndSettle();
        expect(find.text('Tambah Akun'), findsOneWidget);
        await tester.runAsync(() => auth.logout());

        // 5. ApotekerDashboardScreen subtab Chat Pasien pada 360px
        await tester.runAsync(
          () =>
              auth.login(email: 'apoteker@apotekkita.com', password: '123456'),
        );
        await tester.runAsync(
          () => ConsultationService().createThread(
            userId: 'dev-001',
            userName: 'User Uji Chat Panjang Sekali',
            topic: 'Konsultasi Interaksi Obat',
            firstMessage: 'Halo apoteker, mau tanya dosis.',
          ),
        );
        await tester.pumpWidget(
          const MaterialApp(home: ApotekerDashboardScreen()),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Resep & Chat'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chat Pasien'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('User Uji Chat Panjang Sekali'),
          findsOneWidget,
        );
        await tester.runAsync(() => auth.logout());
      },
    );

    testWidgets(
      'MedicineDetailScreen + Keranjang and Beli Sekarang open Shopee-style quantity sheet',
      (WidgetTester tester) async {
        final auth = AuthService();
        final cart = CartService();
        final med = MedicineService().getMedicineByIdSync('med-001')!;

        await tester.runAsync(() async {
          await auth.login(email: 'user@apotekkita.com', password: '123456');
          cart.clearCart();
        });

        await tester.pumpWidget(
          MaterialApp(
            routes: {
              AppRoutes.checkout: (_) => const CheckoutScreen(),
              AppRoutes.cart: (_) => const CartScreen(),
            },
            home: const MedicineDetailScreen(medicineId: 'med-001'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        // Tekan tombol "+ Keranjang" -> muncul bottom sheet pemilih jumlah
        await tester.tap(find.text('+ Keranjang'));
        await tester.pumpAndSettle();
        expect(find.text('Jumlah'), findsOneWidget);
        expect(
          find.text('Maks. pembelian sesuai stok tersedia'),
          findsOneWidget,
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('qty_value_text'))).data,
          '1',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('qty_subtotal_text'))).data,
          formatRupiah(med.price),
        );
        expect(find.text('Masukkan Keranjang (1)'), findsOneWidget);

        // Tambah jumlah jadi 3
        await tester.tap(find.byKey(const Key('qty_increase_button')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('qty_increase_button')));
        await tester.pump();
        expect(
          tester.widget<Text>(find.byKey(const Key('qty_value_text'))).data,
          '3',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('qty_subtotal_text'))).data,
          formatRupiah(med.price * 3),
        );
        expect(find.text('Masukkan Keranjang (3)'), findsOneWidget);

        // Masukkan ke keranjang & cek SnackBar konfirmasi
        await tester.tap(find.byKey(const Key('qty_confirm_button')));
        await tester.pumpAndSettle();
        expect(cart.getItemQuantity('med-001'), 3);
        expect(
          find.text('Berhasil menambahkan 3 ${med.name} ke keranjang'),
          findsOneWidget,
        );

        // Buka lagi dari "Beli Sekarang" -> qty harus reset ke 1
        await tester.tap(find.text('Beli Sekarang'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const Key('qty_value_text'))).data,
          '1',
        );
        expect(find.textContaining('Di keranjang: 3'), findsOneWidget);
        expect(find.text('Lanjut Checkout (1)'), findsOneWidget);

        // Input angka langsung menjadi 2 lalu lanjut checkout
        await tester.tap(find.byKey(const Key('qty_input_tap')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '2');
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const Key('qty_value_text'))).data,
          '2',
        );
        expect(find.text('Lanjut Checkout (2)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('qty_confirm_button')));
        await tester.pumpAndSettle();
        expect(cart.getItemQuantity('med-001'), 5);
        expect(find.byType(CheckoutScreen), findsOneWidget);

        // Buka Detail Obat lagi, tambah ke keranjang lalu tap Lihat -> SnackBar hilang di CartScreen
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: MedicineDetailScreen(medicineId: med.id),
            routes: {AppRoutes.cart: (_) => const CartScreen()},
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        await tester.tap(find.text('+ Keranjang'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('qty_confirm_button')));
        await tester.pumpAndSettle();
        expect(find.text('Lihat'), findsOneWidget);

        await tester.tap(find.text('Lihat'));
        await tester.pumpAndSettle();
        expect(find.byType(CartScreen), findsOneWidget);
        expect(
          find.textContaining('Berhasil menambahkan'),
          findsNothing,
        );

        await tester.runAsync(() async {
          cart.clearCart();
          await auth.logout();
        });
      },
    );

    testWidgets(
      'MedicineDetailScreen disables button as Stok Habis when stock is 0',
      (WidgetTester tester) async {
        final medService = MedicineService();
        final outOfStock = await tester.runAsync(
          () => medService.addMedicine(
            const Medicine(
              id: 'med-empty-test',
              name: 'Obat Kosong Test',
              category: MedicineCategory.obatBebas,
              price: 10000,
              stock: 0,
              imageIcon: 'pill',
              description: 'Stok habis',
              indication: '-',
              ingredients: '-',
              dosage: '-',
              sideEffects: '-',
              warning: '-',
            ),
          ),
        );

        await tester.pumpWidget(
          MaterialApp(home: MedicineDetailScreen(medicineId: outOfStock!.id)),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        expect(find.text('Stok Habis'), findsWidgets);
        final btn = tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Stok Habis'),
        );
        expect(btn.onPressed, isNull);

        await tester.runAsync(() => medService.deleteMedicine(outOfStock.id));
      },
    );
  });

  testWidgets('SplashScreen renders modern layout cleanly on 360x640', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(home: SplashScreen(navigateWhenComplete: false)),
    );
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('ApoteKita', findRichText: true), findsOneWidget);
    expect(
      find.text('Apotek & layanan kesehatan dalam genggaman'),
      findsOneWidget,
    );
    expect(find.text('ApoteKita  •  v1.0.0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ForgotPasswordScreen and RegisterScreen handle narrow 360x640 and keyboard inset without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });

    // Simulasi keyboard terbuka di Lupa Password + pesan error validasi
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: Size(360, 640),
          viewInsets: EdgeInsets.only(bottom: 260),
        ),
        child: MaterialApp(home: ForgotPasswordScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Kirim'));
    await tester.tap(find.text('Kirim'));
    await tester.pumpAndSettle();

    expect(find.text('Email tidak boleh kosong.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Simulasi viewport sempit pada Daftar Akun
    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Daftar di ApoteKita'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Simulasi form Edit Artikel Edukasi di AdminContentTab pada 360px
    await tester.runAsync(
      () => AuthService().login(email: 'admin@apotekkita.com', password: '123456'),
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AdminContentTab())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Artikel Edukasi'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() => AuthService().logout());
  });
}
