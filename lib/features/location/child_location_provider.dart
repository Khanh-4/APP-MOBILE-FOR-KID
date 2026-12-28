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
    east: (other.longitude - longitude) * _longitudeScale,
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
    required this.name,
    required this.center,
    required this.radiusMeters,
  });

  final String name;
  final ChildPosition center;
  final int radiusMeters;

  bool contains(ChildPosition position) =>
      center.distanceTo(position) <= radiusMeters;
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
  ChildLocationProvider({required this.isDemo, this.onZoneEvents})
    : _position = isDemo ? demoCenter.offset(east: -120, north: 75) : null,
      _zones = isDemo
          ? const [
              SafeZone(name: 'Trường', center: demoCenter, radiusMeters: 180),
            ]
          : const [];

  static const demoCenter = ChildPosition(10.8012, 106.7139);

  final bool isDemo;
  final ValueChanged<List<SafeZoneEvent>>? onZoneEvents;
  ChildPosition? _position;
  SosAlert? _latestSos;
  List<SafeZone> _zones;
  List<SafeZoneEvent> _events = const [];

  ChildPosition? get position => _position;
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

  void addZone(SafeZone zone) {
    _zones = List.unmodifiable([..._zones, zone]);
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
}
