import 'package:flutter_test/flutter_test.dart';
import 'package:apotek_kita/main.dart';
import 'package:apotek_kita/app/auth_gate.dart';
import 'package:apotek_kita/screens/auth/login_screen.dart';

void main() {
  testWidgets('ApoteKitaApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ApoteKitaApp());
    await tester.pumpAndSettle();
    expect(find.byType(AuthGate), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
