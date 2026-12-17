import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/location/child_location_provider.dart';

void main() {
  test(
    'SOS preserves the location at send time and suppresses rapid duplicates',
    () {
      final state = ChildLocationProvider(isDemo: true);
      addTearDown(state.dispose);
      final at = DateTime(2026, 12, 17, 10);
      final before = state.position;
      final alert = state.recordSos(at: at);
      expect(alert.position, same(before));

      state.moveDemoPosition();
      expect(state.position, isNot(same(before)));
      expect(alert.position, same(before));
      expect(
        state.recordSos(at: at.add(const Duration(seconds: 1))),
        same(alert),
      );

      final next = state.recordSos(at: at.add(const Duration(seconds: 4)));
      expect(next, isNot(same(alert)));
      expect(next.position, same(state.position));
    },
  );

  test('an SOS can be represented without a GPS fix', () {
    final state = ChildLocationProvider(isDemo: false);
    addTearDown(state.dispose);
    final at = DateTime(2026, 12, 17, 10);
    final alert = state.recordSos(at: at);

    expect(alert.position, isNull);
    expect(alert.sentAt, at);
    expect(state.latestSos, same(alert));
  });
}
