import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import 'child_location_provider.dart';

class ChildLocationMap extends StatelessWidget {
  const ChildLocationMap({
    super.key,
    required this.center,
    required this.position,
    required this.zones,
    required this.selectedCenter,
    required this.onCenterSelected,
    this.isSos = false,
    this.liveTiles = false,
  });

  final ChildPosition center;
  final ChildPosition position;
  final List<SafeZone> zones;
  final ChildPosition? selectedCenter;
  final ValueChanged<ChildPosition>? onCenterSelected;
  final bool isSos;
  final bool liveTiles;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: liveTiles
          ? _LiveChildMap(
              position: position,
              zones: zones,
              selectedCenter: selectedCenter,
              onCenterSelected: onCenterSelected,
              isSos: isSos,
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.biggest;
                final projection = _MapProjection(size, center);
                final marker = projection.project(position);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => onCenterSelected?.call(
                    projection.unproject(details.localPosition),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(
                        painter: _MapPainter(
                          projection: projection,
                          zones: zones,
                          selection: selectedCenter,
                        ),
                      ),
                      Positioned(
                        left: marker.dx - 16,
                        top: marker.dy - 16,
                        child: IgnorePointer(child: _ChildMarker(isSos: isSos)),
                      ),
                      const Positioned(
                        top: 12,
                        left: 12,
                        child: _MapTag('Sơ đồ mô phỏng'),
                      ),
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: _MapTag('100 m', width: 100 * projection.scale),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _LiveChildMap extends StatefulWidget {
  const _LiveChildMap({
    required this.position,
    required this.zones,
    required this.selectedCenter,
    required this.onCenterSelected,
    required this.isSos,
  });

  final ChildPosition position;
  final List<SafeZone> zones;
  final ChildPosition? selectedCenter;
  final ValueChanged<ChildPosition>? onCenterSelected;
  final bool isSos;

  @override
  State<_LiveChildMap> createState() => _LiveChildMapState();
}

class _LiveChildMapState extends State<_LiveChildMap> {
  final _map = MapController();

  static LatLng _point(ChildPosition position) =>
      LatLng(position.latitude, position.longitude);

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: _point(widget.position),
          initialZoom: 16,
          maxZoom: 19,
          onTap: widget.onCenterSelected == null
              ? null
              : (_, point) => widget.onCenterSelected?.call(
                  ChildPosition(point.latitude, point.longitude),
                ),
        ),
        children: [
          TileLayer(
            urlTemplate: const String.fromEnvironment(
              'KIDTIME_MAP_TILE_URL',
              defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            ),
            userAgentPackageName: 'com.kidtime.kidtime',
            maxNativeZoom: 19,
          ),
          CircleLayer(
            circles: [
              for (final zone in widget.zones)
                CircleMarker(
                  point: _point(zone.center),
                  radius: zone.radiusMeters.toDouble(),
                  useRadiusInMeter: true,
                  color: AppColors.success.withValues(alpha: 0.2),
                  borderColor: AppColors.success,
                  borderStrokeWidth: 2,
                ),
            ],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: _point(widget.position),
                width: 32,
                height: 32,
                child: IgnorePointer(child: _ChildMarker(isSos: widget.isSos)),
              ),
              if (widget.selectedCenter case final selected?)
                Marker(
                  point: _point(selected),
                  child: const IgnorePointer(
                    child: Icon(Icons.add_location, color: AppColors.primary),
                  ),
                ),
            ],
          ),
          SafeArea(
            child: SimpleAttributionLayer.singleLink(
              text: '© OpenStreetMap contributors',
              showFlutterMapPrefix: true,
              backgroundColor: Theme.of(context).colorScheme.surface,
              onTap: () => launchUrl(
                Uri.parse('https://www.openstreetmap.org/copyright'),
              ),
            ),
          ),
        ],
      ),
      Positioned(
        top: 8,
        right: 8,
        child: IconButton.filledTonal(
          tooltip: 'Về vị trí của con',
          onPressed: () => _map.move(_point(widget.position), _map.camera.zoom),
          icon: const Icon(Icons.my_location),
        ),
      ),
    ],
  );
}

class _ChildMarker extends StatelessWidget {
  const _ChildMarker({required this.isSos});

  final bool isSos;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: isSos ? 'Vị trí lúc gửi SOS' : 'Vị trí hiện tại của con',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isSos ? AppColors.sos : AppColors.primary,
          shape: BoxShape.circle,
          border: Border.fromBorderSide(
            BorderSide(color: Colors.white, width: 3),
          ),
          boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 8)],
        ),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            isSos ? Icons.warning_amber_rounded : Icons.person,
            size: 17,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _MapTag extends StatelessWidget {
  const _MapTag(this.text, {this.width});
  final String text;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, style: Theme.of(context).textTheme.bodySmall),
            if (width case final length?)
              Container(width: length, height: 2, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _MapProjection {
  _MapProjection(this.size, this.center)
    : scale = math.min(size.width, size.height) / 1100;

  final Size size;
  final ChildPosition center;
  final double scale;

  Offset project(ChildPosition point) {
    final delta = center.offsetsTo(point);
    return Offset(
      size.width / 2 + delta.east * scale,
      size.height / 2 - delta.north * scale,
    );
  }

  ChildPosition unproject(Offset point) => center.offset(
    east: (point.dx - size.width / 2) / scale,
    north: (size.height / 2 - point.dy) / scale,
  );
}

class _MapPainter extends CustomPainter {
  const _MapPainter({
    required this.projection,
    required this.zones,
    required this.selection,
  });

  final _MapProjection projection;
  final List<SafeZone> zones;
  final ChildPosition? selection;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint();
    Offset point(double x, double y) => Offset(x * size.width, y * size.height);

    canvas.drawRect(Offset.zero & size, ink..color = const Color(0xFFEAEDE3));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromPoints(point(.08, .15), point(.37, .51)),
        const Radius.circular(16),
      ),
      ink..color = const Color(0xFFD5E7CF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromPoints(point(.65, .52), point(.91, .82)),
        const Radius.circular(14),
      ),
      ink..color = const Color(0xFFD5E7CF),
    );

    final water = ui.Path()
      ..moveTo(point(.96, 0).dx, 0)
      ..quadraticBezierTo(
        point(.68, .17).dx,
        point(.68, .17).dy,
        point(.92, .44).dx,
        point(.92, .44).dy,
      )
      ..quadraticBezierTo(
        point(1.05, .63).dx,
        point(1.05, .63).dy,
        point(.84, 1).dx,
        size.height,
      );
    canvas.drawPath(
      water,
      ink
        ..color = const Color(0xFFBBDDE8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 30,
    );

    final roads = [
      [point(-.1, .32), point(.77, .37), point(1, .31)],
      [point(-.1, .68), point(.64, .58), point(1, .65)],
      [point(.30, -.1), point(.44, .54), point(.22, 1.1)],
      [point(.65, -.1), point(.60, .38), point(.69, 1.1)],
      [point(-.1, .87), point(.48, .87), point(.80, .74)],
      [point(.11, -.1), point(.13, .26), point(.10, .66)],
    ];
    for (var i = 0; i < roads.length; i++) {
      final width = i < 4 ? 11.0 : 6.0;
      canvas.drawPoints(
        ui.PointMode.polygon,
        roads[i],
        ink
          ..color = const Color(0xFFD7DCD2)
          ..strokeWidth = width + 2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPoints(
        ui.PointMode.polygon,
        roads[i],
        ink
          ..color = Colors.white
          ..strokeWidth = width,
      );
    }

    for (final zone in zones) {
      final center = projection.project(zone.center);
      final radius = zone.radiusMeters * projection.scale;
      canvas.drawCircle(
        center,
        radius,
        ink
          ..style = PaintingStyle.fill
          ..color = const Color(0x3333A376),
      );
      canvas.drawCircle(
        center,
        radius,
        ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.success,
      );
      canvas.drawCircle(center, 3, ink..style = PaintingStyle.fill);
    }
    if (selection case final selected?) {
      final center = projection.project(selected);
      final color = AppColors.primary;
      canvas.drawCircle(
        center,
        11,
        ink
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(center, 4, ink..style = PaintingStyle.fill);
    }
  }

  @override
  bool shouldRepaint(_MapPainter oldDelegate) =>
      oldDelegate.projection.center != projection.center ||
      oldDelegate.zones != zones ||
      oldDelegate.selection != selection;
}
