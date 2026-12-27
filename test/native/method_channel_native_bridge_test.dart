import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/native/method_channel_native_bridge.dart';
import 'package:kidtime/native/native_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(MethodChannelNativeBridge.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late MethodChannelNativeBridge bridge;

  void mockHandler(Future<Object?>? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(() {
    calls = [];
    bridge = MethodChannelNativeBridge();
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  group('events', () {
    const events = EventChannel(MethodChannelNativeBridge.eventChannelName);
    tearDown(() => messenger.setMockStreamHandler(events, null));

    test('parses lock_shown and warning, skips unknown types', () async {
      messenger.setMockStreamHandler(
        events,
        MockStreamHandler.inline(
          onListen: (_, sink) {
            sink
              ..success({
                'type': 'lock_shown',
                'reason': 'daily_limit',
                'packageName': 'com.android.chrome',
              })
              ..success({'type': 'usage_tick', 'totalMin': 87})
              ..success({'type': 'warning', 'minutesLeft': 5})
              ..success('not a map')
              ..endOfStream();
          },
        ),
      );

      expect(await bridge.events.toList(), const [
        LockShownEvent(
          reason: 'daily_limit',
          packageName: 'com.android.chrome',
        ),
        WarningEvent(minutesLeft: 5),
      ]);
    });

    test('platform errors become NativeBridgeException', () {
      messenger.setMockStreamHandler(
        events,
        MockStreamHandler.inline(
          onListen: (_, sink) => sink.error(code: 'BOOM', message: 'hỏng'),
        ),
      );

      expect(
        bridge.events.first,
        throwsA(
          isA<NativeBridgeException>().having((e) => e.code, 'code', 'BOOM'),
        ),
      );
    });
  });

  test('getUsageToday parses the contract map', () async {
    mockHandler(
      (_) async => {
        'totalMin': 42,
        'apps': {'com.example.game': 30, 'com.example.video': 12},
      },
    );

    final usage = await bridge.getUsageToday();

    expect(calls.single.method, 'getUsageToday');
    expect(usage.totalMinutes, 42);
    expect(usage.appsByMinutesDesc.map((e) => e.key), [
      'com.example.game',
      'com.example.video',
    ]);
  });

  test('getPermissionStatus treats missing keys as not granted', () async {
    mockHandler((_) async => {'usage': true, 'location': 'foreground'});

    final status = await bridge.getPermissionStatus();

    expect(
      status,
      const PermissionStatus(
        usage: true,
        overlay: false,
        notifications: false,
        batteryIgnored: false,
        location: LocationPermission.foreground,
      ),
    );
  });

  test('getPermissionStatus reads autostart when the device has it', () async {
    mockHandler((_) async => {'autostart': false});

    expect((await bridge.getPermissionStatus()).autostart, isFalse);
  });

  test('openPermissionSettings sends the type name', () async {
    mockHandler((_) async => null);

    await bridge.openPermissionSettings(PermissionType.overlay);

    expect(calls.single.method, 'openPermissionSettings');
    expect(calls.single.arguments, {'type': 'overlay'});
  });

  test(
    'PlatformException becomes NativeBridgeException with the same code',
    () {
      mockHandler(
        (_) => throw PlatformException(code: 'PERMISSION_DENIED', message: 'x'),
      );

      expect(
        bridge.getUsageToday(),
        throwsA(
          isA<NativeBridgeException>().having(
            (e) => e.code,
            'code',
            NativeBridgeException.permissionDenied,
          ),
        ),
      );
    },
  );

  test('requestNotificationPermission returns the native answer', () async {
    mockHandler((_) async => true);

    expect(await bridge.requestNotificationPermission(), isTrue);
    expect(calls.single.method, 'requestNotificationPermission');
  });

  test('openPermissionSettings supports notifications', () async {
    mockHandler((_) async => null);

    await bridge.openPermissionSettings(PermissionType.notifications);

    expect(calls.single.arguments, {'type': 'notifications'});
  });

  test('updateRules sends the rules map as arguments', () async {
    mockHandler((_) async => null);

    await bridge.updateRules({
      'appLimits': {'com.google.android.youtube': 30},
      'paused': false,
    });

    expect(calls.single.method, 'updateRules');
    expect(calls.single.arguments, {
      'appLimits': {'com.google.android.youtube': 30},
      'paused': false,
    });
  });

  test('startMonitoring sends the childId', () async {
    mockHandler((_) async => null);

    await bridge.startMonitoring('child-an');

    expect(calls.single.method, 'startMonitoring');
    expect(calls.single.arguments, {'childId': 'child-an'});
  });

  test('stopMonitoring returns the native decision', () async {
    mockHandler((_) async => false);

    final stopped = await bridge.stopMonitoring(pin: '1234');

    expect(stopped, isFalse);
    expect(calls.single.arguments, {'pin': '1234'});
  });

  test('getMonitoringStatus parses the map', () async {
    mockHandler(
      (_) async => {
        'enabled': true,
        'running': true,
        'childId': 'child-an',
        'lastTotalMin': 12,
        'lastTickAt': 1000,
      },
    );

    final status = await bridge.getMonitoringStatus();

    expect(
      status,
      MonitoringStatus(
        enabled: true,
        running: true,
        childId: 'child-an',
        lastTotalMinutes: 12,
        lastTickAt: DateTime.fromMillisecondsSinceEpoch(1000),
      ),
    );
  });

  test('getMonitoringStatus reads when a permission was lost', () async {
    mockHandler(
      (_) async => {'enabled': true, 'running': true, 'permissionLostAt': 5000},
    );

    final status = await bridge.getMonitoringStatus();

    expect(status.permissionLostAt, DateTime.fromMillisecondsSinceEpoch(5000));
  });

  test('getMonitoringStatus keeps restored incidents in the log', () async {
    mockHandler(
      (_) async => {
        'enabled': true,
        'permissionIncidents': [
          {
            'lostAt': 1000,
            'restoredAt': 2000,
            'missing': ['usage', 'overlay'],
          },
          {
            'lostAt': 3000,
            'restoredAt': 0,
            'missing': ['overlay'],
          },
        ],
      },
    );

    final status = await bridge.getMonitoringStatus();

    expect(status.permissionIncidents, [
      PermissionIncident(
        lostAt: DateTime.fromMillisecondsSinceEpoch(1000),
        restoredAt: DateTime.fromMillisecondsSinceEpoch(2000),
        missing: const ['usage', 'overlay'],
      ),
      PermissionIncident(
        lostAt: DateTime.fromMillisecondsSinceEpoch(3000),
        missing: const ['overlay'],
      ),
    ]);
  });

  test('getMonitoringStatus without a tick has no lastTickAt', () async {
    mockHandler(
      (_) async => {'enabled': false, 'lastTickAt': 0, 'permissionLostAt': 0},
    );

    final status = await bridge.getMonitoringStatus();

    expect(status, MonitoringStatus.off);
  });

  test('missing native side becomes NOT_AVAILABLE', () {
    // Không đăng ký handler: giống chạy trên nền tảng không có code Kotlin.
    expect(
      bridge.getPermissionStatus(),
      throwsA(
        isA<NativeBridgeException>().having(
          (e) => e.code,
          'code',
          'NOT_AVAILABLE',
        ),
      ),
    );
  });
}
