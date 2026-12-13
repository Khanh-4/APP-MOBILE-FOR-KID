import 'dart:async';

import 'package:flutter/services.dart';

import 'native_bridge.dart';

/// [NativeBridge] thật: gọi Kotlin qua kênh `kidtime/control` và nghe
/// `kidtime/events` (xem `MainActivity.kt`, `NativeEvents.kt`). Chỉ dùng trên Android.
class MethodChannelNativeBridge implements NativeBridge {
  MethodChannelNativeBridge({
    this._channel = const MethodChannel(channelName),
    this._eventChannel = const EventChannel(eventChannelName),
  });

  static const channelName = 'kidtime/control';
  static const eventChannelName = 'kidtime/events';

  final MethodChannel _channel;
  final EventChannel _eventChannel;

  /// Broadcast: một lần nghe phía native dùng chung cho mọi người nghe phía Dart;
  /// native chỉ được báo `onCancel` khi người nghe cuối cùng huỷ.
  @override
  late final Stream<NativeEvent> events = _eventChannel
      .receiveBroadcastStream()
      .transform(
        StreamTransformer<Object?, NativeEvent>.fromHandlers(
          handleData: (data, sink) {
            final event = NativeEvent.fromMap(data);
            if (event != null) sink.add(event);
          },
          handleError: (error, stackTrace, sink) =>
              sink.addError(_toBridgeError(error), stackTrace),
        ),
      );

  @override
  Future<PermissionStatus> getPermissionStatus() async {
    final map = await _invoke<Map<Object?, Object?>>('getPermissionStatus');
    return PermissionStatus.fromMap(map ?? const {});
  }

  @override
  Future<void> openPermissionSettings(PermissionType type) =>
      _invoke<void>('openPermissionSettings', {'type': type.name});

  @override
  Future<bool> requestNotificationPermission() async =>
      await _invoke<bool>('requestNotificationPermission') ?? false;

  @override
  Future<UsageToday> getUsageToday() async {
    final map = await _invoke<Map<Object?, Object?>>('getUsageToday');
    return UsageToday.fromMap(map ?? const {});
  }

  @override
  Future<void> startMonitoring(String childId) =>
      _invoke<void>('startMonitoring', {'childId': childId});

  @override
  Future<void> updateRules(Map<String, Object?> rules) =>
      _invoke<void>('updateRules', rules);

  @override
  Future<bool> stopMonitoring({String? pin}) async =>
      await _invoke<bool>('stopMonitoring', {'pin': pin}) ?? false;

  @override
  Future<MonitoringStatus> getMonitoringStatus() async {
    final map = await _invoke<Map<Object?, Object?>>('getMonitoringStatus');
    return map == null ? MonitoringStatus.off : MonitoringStatus.fromMap(map);
  }

  /// Đổi [PlatformException] thành [NativeBridgeException] để tầng trên
  /// không phụ thuộc vào `package:flutter/services.dart`.
  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw NativeBridgeException(e.code, e.message);
    } on MissingPluginException catch (e) {
      throw NativeBridgeException('NOT_AVAILABLE', e.message);
    }
  }

  static Object _toBridgeError(Object error) => switch (error) {
    PlatformException(:final code, :final message) => NativeBridgeException(
      code,
      message,
    ),
    MissingPluginException(:final message) => NativeBridgeException(
      'NOT_AVAILABLE',
      message,
    ),
    _ => error,
  };
}
