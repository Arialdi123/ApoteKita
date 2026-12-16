import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apotek_kita/widgets/swipe_to_confirm.dart';

void main() {
  testWidgets('requires a near-complete swipe and confirms only once', (
    tester,
  ) async {
    var confirmations = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: SwipeToConfirm(
                label: 'Geser untuk konfirmasi',
                onConfirmed: () => confirmations++,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.drag(find.byType(SwipeToConfirm), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(confirmations, 0);

    await tester.drag(find.byType(SwipeToConfirm), const Offset(260, 0));
    await tester.pumpAndSettle();
    expect(confirmations, 1);

    await tester.drag(find.byType(SwipeToConfirm), const Offset(260, 0));
    await tester.pumpAndSettle();
    expect(confirmations, 1);
  });
}
