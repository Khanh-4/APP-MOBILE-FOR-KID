import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/child_profile.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/fake_child_repository.dart';
import '../location/child_location_provider.dart';
import '../settings/parent_notifications.dart';
import '../settings/security_settings.dart';
import 'child_usage_today.dart';

/// Trạng thái danh sách con cho dashboard phụ huynh (FR-06, FR-10).
///
/// Mẫu chung cho cả nhóm: Provider nghe Stream từ repository, giữ trạng thái
/// loading/error, và gọi `notifyListeners()` khi có thay đổi.
class ChildrenProvider extends ChangeNotifier {
  ChildrenProvider({
    required this._repository,
    required String parentUid,
    Stream<Map<String, ChildUsageToday>>? usageUpdates,
  }) {
    _isDemoParent =
        _repository is FakeChildRepository &&
        parentUid == FakeChildRepository.demoParentUid;
    usesDemoUsage = usageUpdates == null && _isDemoParent;
    notifications = ParentNotifications(isDemo: _isDemoParent);
    security = SecuritySettings(isDemo: _isDemoParent);
    if (_repository is! FakeChildRepository) {
      _offlineTimer = Timer.periodic(
        const Duration(minutes: 1),
        (_) => _checkOfflineChildren(),
      );
    }
    _usageByChildId = usesDemoUsage ? _demoUsageByChildId : const {};
    _subscription = _repository
        .watchChildren(parentUid)
        .listen(_onData, onError: _onError);
    if (usageUpdates != null) {
      _isLoadingUsage = true;
      _usageSubscription = usageUpdates.listen(
        _onUsage,
        onError: _onUsageError,
        onDone: () {
          if (_isLoadingUsage) _onUsage(const {});
        },
      );
    }
  }

  static final _demoUsageByChildId = {
    'child-an': ChildUsageToday(
      totalMinutes: 87,
      allowedMinutes: 120,
      apps: const [
        AppUsage(name: 'YouTube', minutes: 42),
        AppUsage(name: 'Chrome', minutes: 15),
        AppUsage(name: 'Roblox', minutes: 30),
      ],
    ),
  };

  final ChildRepository _repository;
  late final bool usesDemoUsage;
  late final bool _isDemoParent;
  late final ParentNotifications notifications;
  late final SecuritySettings security;
  Timer? _offlineTimer;
  final _locationByChild = <String, ChildLocationProvider>{};

  ChildLocationProvider locationFor(String childId) =>
      _locationByChild.putIfAbsent(
        childId,
        () => ChildLocationProvider(
          isDemo: _isDemoParent,
          onZoneEvents: (events) => _recordZoneEvents(childId, events),
        ),
      );
  SosAlert? sosFor(String childId) => _locationByChild[childId]?.latestSos;

  SosAlert? sendDemoSos() {
    if (!_isDemoParent) return null;
    const childId = 'child-an';
    if (!_children.any((child) => child.id == childId && child.isPaired)) {
      return null;
    }
    final location = locationFor(childId);
    final previous = location.latestSos;
    final alert = location.recordSos(at: DateTime.now());
    if (!identical(previous, alert)) {
      final name = _children.firstWhere((child) => child.id == childId).name;
      notifications.add(
        ParentNotice(
          id: 'sos:$childId:${alert.sentAt.microsecondsSinceEpoch}',
          type: ParentNoticeType.sos,
          message: '$name đã gửi SOS.',
          createdAt: alert.sentAt,
        ),
      );
      notifyListeners();
    }
    return alert;
  }

  late Map<String, ChildUsageToday> _usageByChildId;
  StreamSubscription<Map<String, ChildUsageToday>>? _usageSubscription;
  bool _isLoadingUsage = false;
  bool _hasUsageError = false;

  String? get usageStatusMessage {
    if (_isLoadingUsage) return 'Đang tải dữ liệu sử dụng…';
    if (_hasUsageError) {
      return 'Không tải được dữ liệu sử dụng. Chờ kết nối lại.';
    }
    return null;
  }

  ChildUsageToday? usageTodayFor(String childId) => _usageByChildId[childId];
  late final StreamSubscription<List<ChildProfile>> _subscription;

  List<ChildProfile> _children = const [];
  bool _isLoading = true;
  String? _errorMessage;

  List<ChildProfile> get children => _children;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> togglePause(ChildProfile child) async {
    try {
      await _repository.setPaused(childId: child.id, paused: !child.paused);
    } catch (e) {
      debugPrint('togglePause(${child.id}) thất bại: $e');
      _errorMessage = 'Không đổi được trạng thái tạm dừng. Thử lại sau.';
      notifyListeners();
    }
  }

  void _recordZoneEvents(String childId, List<SafeZoneEvent> events) {
    final child = _children
        .where((profile) => profile.id == childId)
        .firstOrNull;
    if (child == null) return;
    for (final (index, event) in events.indexed) {
      notifications.add(
        ParentNotice(
          id: 'zone:$childId:${event.at.microsecondsSinceEpoch}:${event.zoneName}:${event.entered}:$index',
          type: event.entered
              ? ParentNoticeType.zoneEntered
              : ParentNoticeType.zoneExited,
          message:
              '${child.name} đã ${event.entered ? 'vào' : 'rời'} vùng ${event.zoneName}.',
          createdAt: event.at,
        ),
      );
    }
  }

  void _checkOfflineChildren() {
    if (_repository is FakeChildRepository) return;
    final now = DateTime.now();
    for (final child in _children) {
      final lastSeen = child.lastSeen;
      if (child.isPaired && lastSeen != null) {
        notifications.recordOffline(
          childId: child.id,
          childName: child.name,
          lastSeen: lastSeen,
          now: now,
        );
      }
    }
  }

  void _onData(List<ChildProfile> children) {
    _children = children;
    _checkOfflineChildren();
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  void _onError(Object error) {
    debugPrint('watchChildren lỗi: $error');
    _isLoading = false;
    _errorMessage = 'Không tải được danh sách con.';
    notifyListeners();
  }

  void _onUsage(Map<String, ChildUsageToday> usage) {
    _usageByChildId = Map.unmodifiable(usage);
    _isLoadingUsage = false;
    _hasUsageError = false;
    notifyListeners();
  }

  void _onUsageError(Object error) {
    debugPrint('usageUpdates lỗi: $error');
    _usageByChildId = const {};
    _isLoadingUsage = false;
    _hasUsageError = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription.cancel();
    _usageSubscription?.cancel();
    _offlineTimer?.cancel();
    notifications.dispose();
    security.dispose();
    for (final location in _locationByChild.values) {
      location.dispose();
    }
    super.dispose();
  }
}
