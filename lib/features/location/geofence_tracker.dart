import 'child_location_provider.dart';

typedef ZoneCrossing = ({SafeZone zone, bool entered});

/// Establishes the initial side without an alert. An uncertain GPS reading
/// near a boundary preserves the most recent confirmed side.
class GeofenceTracker {
  final _zones = <String, SafeZone>{};
  final _inside = <String, bool>{};
  ChildLocationFix? _lastFix;

  void setZones(List<SafeZone> zones) {
    final current = {for (final zone in zones) ?zone.id: zone};
    _inside.removeWhere((id, _) => !current.containsKey(id));
    for (final entry in current.entries) {
      final previous = _zones[entry.key];
      final zone = entry.value;
      if (previous?.radiusMeters == zone.radiusMeters &&
          previous?.center.latitude == zone.center.latitude &&
          previous?.center.longitude == zone.center.longitude) {
        continue;
      }
      _inside.remove(entry.key);
      final fix = _lastFix;
      if (fix != null) {
        final side = _side(zone, fix);
        if (side != null) _inside[entry.key] = side;
      }
    }
    _zones
      ..clear()
      ..addAll(current);
  }

  List<ZoneCrossing> update(ChildLocationFix fix) {
    if (_lastFix case final previous? when fix.at.isBefore(previous.at)) {
      return const [];
    }
    _lastFix = fix;
    final events = <ZoneCrossing>[];
    for (final entry in _zones.entries) {
      final side = _side(entry.value, fix);
      if (side == null) continue;
      final previous = _inside[entry.key];
      _inside[entry.key] = side;
      if (previous != null && previous != side) {
        events.add((zone: entry.value, entered: side));
      }
    }
    return events;
  }

  bool? _side(SafeZone zone, ChildLocationFix fix) {
    final distance = zone.center.distanceTo(fix.position);
    if (distance + fix.accuracy <= zone.radiusMeters) return true;
    if (distance - fix.accuracy > zone.radiusMeters) return false;
    return null;
  }
}
