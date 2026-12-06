import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gondar_smart_traffic/main.dart';

void main() {
  testWidgets('Gondar Smart Traffic app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const GondarTrafficApp());
    expect(find.byIcon(Icons.menu), findsNothing);
  });
}