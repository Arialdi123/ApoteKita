import 'package:apotek_kita/widgets/custom_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('reusable glass widgets render and retain tap callbacks', (
    tester,
  ) async {
    var cardTapped = false;
    var selectedIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: const ModernAppBar(title: 'ApoteKita'),
          body: ListView(
            children: [
              StaggeredFadeIn(child: const Text('Staggered item')),
              const ShimmerSkeleton(width: 120),
              AnimatedTapCard(
                onTap: () => cardTapped = true,
                child: const Text('Tap me'),
              ),
            ],
          ),
          bottomNavigationBar: FloatingBottomNav(
            selectedIndex: selectedIndex,
            onTap: (index) => selectedIndex = index,
            items: const [
              FloatingNavItem(icon: Icons.home_outlined, label: 'Home'),
              FloatingNavItem(
                icon: Icons.shopping_bag_outlined,
                label: 'Orders',
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('ApoteKita'), findsOneWidget);
    expect(find.text('Staggered item'), findsOneWidget);
    expect(find.text('Tap me'), findsOneWidget);

    await tester.tap(find.text('Tap me'));
    expect(cardTapped, isTrue);

    await tester.tap(find.byIcon(Icons.shopping_bag_outlined));
    expect(selectedIndex, 1);
  });
}
