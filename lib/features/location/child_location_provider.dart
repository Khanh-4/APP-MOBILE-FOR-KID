import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Geographic coordinates and short-range distances for safe zones.
@immutable
class ChildPosition {
  const ChildPosition(this.latitude, this.longitude);

  static const _metersPerDegree = 111195.0;

  final double latitude;
  final double longitude;

  String get coordinates =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  double get _longitudeScale =>
      _metersPerDegree * math.cos(latitude * math.pi / 180);

  ChildPosition offset({double east = 0, double north = 0}) => ChildPosition(
    latitude + north / _metersPerDegree,
    longitude + east / _longitudeScale,
  );

  ({double east, double north}) offsetsTo(ChildPosition other) => (
    east: (((other.longitude - longitude + 540) % 360) - 180) * _longitudeScale,
    north: (other.latitude - latitude) * _metersPerDegree,
  );

  double distanceTo(ChildPosition other) {
    final offset = offsetsTo(other);
    return math.sqrt(offset.east * offset.east + offset.north * offset.north);
  }
}

@immutable
class SafeZone {
  const SafeZone({
    this.id,
    required this.name,
    required this.center,
    required this.radiusMeters,
  });

  final String? id;
  final String name;
  final ChildPosition center;
  final int radiusMeters;

  bool contains(ChildPosition position) =>
      center.distanceTo(position) <= radiusMeters;
}

@immutable
class ChildLocationFix {
  const ChildLocationFix(
    this.position, {
    required this.at,
    required this.accuracy,
  });

  final ChildPosition position;
  final DateTime at;
  final double accuracy;
}

@immutable
class SafeZoneEvent {
  const SafeZoneEvent({
    required this.zoneName,
    required this.entered,
    required this.at,
  });

  final String zoneName;
  final bool entered;
  final DateTime at;
}

@immutable
class SosAlert {
  const SosAlert({required this.sentAt, required this.position});

  final DateTime sentAt;
  final ChildPosition? position;
}

class ChildLocationProvider extends ChangeNotifier {
  ChildLocationProvider({
    required this.isDemo,
    this.onZoneEvents,
    Stream<ChildLocationFix?>? locationUpdates,
    Stream<List<SafeZone>>? zoneUpdates,
    this.saveZone,
  }) : _position = isDemo ? demoCenter.offset(east: -120, north: 75) : null,
       _zones = isDemo
           ? const [
               SafeZone(name: 'Trường', center: demoCenter, radiusMeters: 180),
             ]
           : const [] {
    _locationSubscription = locationUpdates?.listen(
      (fix) {
        _position = fix?.position;
        _lastFix = fix;
        _locationFailed = false;
        notifyListeners();
      },
      onError: (Object error) {
        _locationFailed = true;
        notifyListeners();
      },
    );
    _zoneSubscription = zoneUpdates?.listen(
      (zones) {
        _zones = zones;
        _zonesFailed = false;
        notifyListeners();
      },
      onError: (Object error) {
        _zonesFailed = true;
        notifyListeners();
      },
    );
  }

  static const demoCenter = ChildPosition(10.8012, 106.7139);

  final bool isDemo;
  final ValueChanged<List<SafeZoneEvent>>? onZoneEvents;
  final Future<void> Function(SafeZone)? saveZone;
  StreamSubscription<ChildLocationFix?>? _locationSubscription;
  StreamSubscription<List<SafeZone>>? _zoneSubscription;
  ChildLocationFix? _lastFix;
  bool _locationFailed = false;
  bool _zonesFailed = false;
  ChildPosition? _position;
  SosAlert? _latestSos;
  List<SafeZone> _zones;
  List<SafeZoneEvent> _events = const [];

  ChildPosition? get position => _position;
  ChildLocationFix? get lastFix => _lastFix;
  bool get usesFirestore => saveZone != null;
  bool get hasError => _locationFailed || _zonesFailed;
  SosAlert? get latestSos => _latestSos;

  SosAlert recordSos({required DateTime at}) {
    final recent = _latestSos;
    if (recent != null &&
        !at.isBefore(recent.sentAt) &&
        at.difference(recent.sentAt) < const Duration(seconds: 3)) {
      return recent;
    }
    final alert = SosAlert(sentAt: at, position: _position);
    _latestSos = alert;
    notifyListeners();
    return alert;
  }

  List<SafeZone> get zones => _zones;
  List<SafeZoneEvent> get events => _events;

  Future<void> addZone(SafeZone zone) async {
    if (saveZone case final save?) {
      await save(zone);
      return;
    }
    _zones = List.unmodifiable([..._zones, zone]);
    notifyListeners();
  }

  void updateCloudHistory(List<SafeZoneEvent> events) {
    _events = events;
    notifyListeners();
  }

  void updatePosition(ChildPosition next, {required DateTime at}) {
    final before = _position;
    if (before != null) {
      final newEvents = <SafeZoneEvent>[];
      for (final zone in _zones) {
        final entered = zone.contains(next);
        if (zone.contains(before) != entered) {
          newEvents.add(
            SafeZoneEvent(zoneName: zone.name, entered: entered, at: at),
          );
        }
      }
      if (newEvents.isNotEmpty) {
        _events = List.unmodifiable([...newEvents, ..._events].take(20));
        onZoneEvents?.call(newEvents);
      }
    }
    _position = next;
    notifyListeners();
  }

  void moveDemoPosition() {
    if (!isDemo) return;
    final zone = _zones.first;
    final next = zone.contains(_position!)
        ? zone.center.offset(east: zone.radiusMeters + 85, north: -35)
        : zone.center.offset(east: -120, north: 75);
    updatePosition(next, at: DateTime.now());
  }

  @override
  void dispose() {
    unawaited(_locationSubscription?.cancel());
    unawaited(_zoneSubscription?.cancel());
    super.dispose();
  }
}
