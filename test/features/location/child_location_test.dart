import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/location/child_location_map.dart';
import 'package:kidtime/features/location/child_location_provider.dart';
import 'package:kidtime/features/location/child_location_screen.dart';
import 'package:provider/provider.dart';

void main() {
  test('records entry and exit only when the position crosses a safe zone', () {
    final state = ChildLocationProvider(isDemo: false);
    addTearDown(state.dispose);
    const center = ChildLocationProvider.demoCenter;
    state.addZone(
      const SafeZone(name: 'Nhà', center: center, radiusMeters: 100),
    );
    final time = DateTime(2026, 12, 17, 10);
    state.updatePosition(center.offset(east: 150), at: time);
    expect(state.events, isEmpty);

    state.updatePosition(center.offset(east: 50), at: time);
    state.updatePosition(center.offset(east: 40), at: time);
    state.updatePosition(center.offset(east: 150), at: time);
    expect(state.events.map((event) => event.entered), [false, true]);
    expect(state.events.every((event) => event.zoneName == 'Nhà'), isTrue);
  });

  testWidgets('creates a safe zone with a chosen radius', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final state = ChildLocationProvider(isDemo: true);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(
          value: state,
          child: const ChildLocationScreen(childName: 'Bé An'),
        ),
      ),
    );

    final map = find.byType(ChildLocationMap);
    await tester.tapAt(tester.getCenter(map) + const Offset(40, 20));
    await tester.pumpAndSettle();
    final addButton = find.widgetWithText(FilledButton, 'Thêm vùng an toàn');
    await tester.scrollUntilVisible(addButton, 120);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu vùng'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập tên vùng an toàn'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '  Nhà  ');
    tester.widget<Slider>(find.byType(Slider)).onChanged!(300);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu vùng'));
    await tester.pumpAndSettle();

    expect(state.zones.last.name, 'Nhà');
    expect(state.zones.last.radiusMeters, 300);
    expect(
      state.zones.last.center.longitude,
      greaterThan(state.position!.longitude),
    );
    expect(state.events, isEmpty);
    await tester.ensureVisible(find.text('Nhà'));
    expect(find.text('Bán kính 300 m'), findsOneWidget);
  });
}
