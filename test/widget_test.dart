import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ourteam/main.dart';

void main() {
  testWidgets('Loads the dashboard and opens the calendar', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const OurTeamApp());
    await tester.pumpAndSettle();
    expect(find.byType(MaterialApp),findsOneWidget);
    expect(find.byType(NavigationBar),findsOneWidget);
    expect(find.text('Our Team'),findsOneWidget);
    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    expect(find.text('اختر التاريخ'),findsOneWidget);
  });
}
