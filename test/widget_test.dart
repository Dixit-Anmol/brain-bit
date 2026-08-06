import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:brainbit_app/main.dart';

void main() {
  testWidgets('collector shell renders', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('BrainBit Research Collector'), findsOneWidget);
    expect(find.text('Acquisition Setup'), findsOneWidget);
    expect(find.text('Scan Devices'), findsOneWidget);
    expect(find.text('Open Demo Session'), findsOneWidget);
  });

  testWidgets('device screen renders on compact desktop widths',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Open Demo Session'));
    await tester.pumpAndSettle();

    expect(find.text('Demo BrainBit'), findsOneWidget);
    expect(find.text('Session Control'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
  });
}
