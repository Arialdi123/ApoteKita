import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apotek_kita/screens/user/order_success_screen.dart';

void main() {
  testWidgets('renders the animated order confirmation screen', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OrderSuccessScreen(orderId: 'missing-order')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pesanan Berhasil Dibuat!'), findsOneWidget);
    expect(find.text('Lihat Detail Pesanan'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
