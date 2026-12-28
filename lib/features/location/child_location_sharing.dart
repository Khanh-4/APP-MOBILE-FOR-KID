import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/child_device_repository.dart';
import '../../data/repositories/firestore_child_device_repository.dart';
import '../pairing/child_pairing_gate.dart';
import 'child_location_provider.dart';
import 'firestore_child_location.dart';
import 'geofence_tracker.dart';

class ChildLocationSharing extends StatelessWidget {
  const ChildLocationSharing({super.key});

  @override
  Widget build(BuildContext context) {
    final child = context.read<PairedChild?>();
    if (child == null ||
        context.read<ChildDeviceRepository?>()
            is! FirestoreChildDeviceRepository) {
      return const SizedBox.shrink();
    }
    return _LocationControl(
      key: ValueKey(child.childId),
      childId: child.childId,
    );
  }
}

class _LocationControl extends StatefulWidget {
  const _LocationControl({super.key, required this.childId});

  final String childId;

  @override
  State<_LocationControl> createState() => _LocationControlState();
}

class _LocationControlState extends State<_LocationControl> {
  final _store = FirestoreChildLocation();
  StreamSubscription<List<SafeZone>>? _zones;
  StreamSubscription<Position>? _positions;
  GeofenceTracker? _tracker;
  ChildLocationFix? _latestFix;
  bool _starting = false;
  String? _status;
  bool _zoneError = false;

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _status = 'Đang kiểm tra quyền vị trí…';
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          setState(() => _status = 'Hãy bật vị trí trong Cài đặt Android.');
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        setState(() => _status = 'Hãy cho KidTime quyền vị trí để chia sẻ.');
        return;
      }
      final tracker = _tracker = GeofenceTracker();
      _zones = _store
          .watchZones(widget.childId)
          .listen(
            (zones) {
              tracker.setZones(zones);
              if (_zoneError && mounted) setState(() => _zoneError = false);
            },
            onError: (Object error) {
              if (mounted) setState(() => _zoneError = true);
            },
          );
      _positions =
          Geolocator.getPositionStream(
            locationSettings: AndroidSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 15,
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'KidTime đang chia sẻ vị trí',
                notificationText: 'Mở KidTime để dừng chia sẻ với bố mẹ.',
              ),
            ),
          ).listen(
            (position) => unawaited(_publish(position, tracker)),
            onError: (Object error) => unawaited(
              _stop('Không lấy được vị trí. Kiểm tra cài đặt rồi thử lại.'),
            ),
          );
      setState(() => _status = 'Đang lấy vị trí…');
    } catch (_) {
      if (mounted) await _stop('Chưa bật được chia sẻ vị trí.');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _publish(Position reading, GeofenceTracker tracker) async {
    if (!mounted || _tracker != tracker) return;
    final fix = ChildLocationFix(
      ChildPosition(reading.latitude, reading.longitude),
      at: reading.timestamp,
      accuracy: reading.accuracy,
    );
    if (!fix.accuracy.isFinite || fix.accuracy < 0) return;
    final previous = _latestFix;
    if (previous != null && fix.at.isBefore(previous.at)) return;
    final events = tracker.update(fix);
    if (previous != null &&
        events.isEmpty &&
        fix.position.distanceTo(previous.position) < 5 &&
        fix.at.difference(previous.at) < const Duration(minutes: 1)) {
      return;
    }
    _latestFix = fix;
    setState(() => _status = 'Đang đồng bộ: ${fix.position.coordinates}');
    var message = 'Đã chia sẻ: ${fix.position.coordinates}';
    try {
      await _store.publishFix(widget.childId, fix, events);
    } catch (_) {
      message = 'Không đồng bộ được vị trí.';
    }
    if (mounted && _tracker == tracker && identical(_latestFix, fix)) {
      setState(() => _status = message);
    }
  }

  Future<void> _stop(String message) async {
    final positions = _positions;
    final zones = _zones;
    _positions = null;
    _zones = null;
    _tracker = null;
    _latestFix = null;
    if (mounted) {
      setState(() {
        _status = message;
        _zoneError = false;
      });
    }
    await positions?.cancel();
    await zones?.cancel();
  }

  @override
  void dispose() {
    _tracker = null;
    unawaited(_positions?.cancel());
    unawaited(_zones?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sharing = _positions != null;
    return Column(
      children: [
        TextButton.icon(
          onPressed: _starting
              ? null
              : sharing
              ? () => _stop('Đã dừng chia sẻ vị trí.')
              : _start,
          icon: const Icon(Icons.location_on_outlined),
          label: Text(
            sharing ? 'Dừng chia sẻ vị trí' : 'Chia sẻ vị trí với bố mẹ',
          ),
        ),
        if (_status case final text?) Text(text, textAlign: TextAlign.center),
        if (_zoneError) const Text('Chưa đồng bộ được vùng an toàn.'),
      ],
    );
  }
}
