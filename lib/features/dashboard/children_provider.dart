import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/child_profile.dart';
import '../../data/models/child_request.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/fake_child_repository.dart';
import '../../data/repositories/firestore_child_repository.dart';
import '../location/child_location_provider.dart';
import '../location/firestore_child_location.dart';
import '../reports/firestore_usage_report.dart';
import '../reports/usage_report.dart';
import '../settings/firestore_parent_notifications.dart';
import '../settings/firestore_pin_store.dart';
import '../settings/parent_notifications.dart';
import '../settings/security_settings.dart';
import 'child_usage_today.dart';
import 'firestore_dashboard_usage.dart';

/// Trạng thái danh sách con cho dashboard phụ huynh (FR-06, FR-10).
///
/// Mẫu chung cho cả nhóm: Provider nghe Stream từ repository, giữ trạng thái
/// loading/error, và gọi `notifyListeners()` khi có thay đổi.
class ChildrenProvider extends ChangeNotifier {
  ChildrenProvider({
    required this._repository,
    required String parentUid,
    Stream<Map<String, ChildUsageToday>>? usageUpdates,
    FirestoreDashboardUsage? firestoreUsage,
    FirestoreUsageReport? firestoreReport,
    FirestoreParentNotifications? firestoreNotifications,
    DateTime Function()? clock,
  }) {
    _isDemoParent =
        _repository is FakeChildRepository &&
        parentUid == FakeChildRepository.demoParentUid;
    _clock = clock ?? DateTime.now;
    _firestoreUsage = usageUpdates != null
        ? null
        : firestoreUsage ??
              (_repository is FirestoreChildRepository
                  ? FirestoreDashboardUsage()
                  : null);
    _firestoreReport =
        firestoreReport ??
        (_repository is FirestoreChildRepository
            ? FirestoreUsageReport()
            : null);
    usesDemoUsage =
        usageUpdates == null && _firestoreUsage == null && _isDemoParent;
    _firestoreNotifications =
        firestoreNotifications ??
        (_repository is FirestoreChildRepository
            ? FirestoreParentNotifications()
            : null);
    _firestoreLocation = _repository is FirestoreChildRepository
        ? FirestoreChildLocation()
        : null;
    notifications = ParentNotifications(
      isDemo: _isDemoParent,
      markSeen: _firestoreNotifications?.markSeen,
    );
    final realSecurity = _repository is FirestoreChildRepository;
    security = SecuritySettings(
      isDemo: _isDemoParent,
      parentUid: realSecurity ? parentUid : null,
      pinStore: realSecurity ? FirestorePinStore() : null,
    );
    if (_repository is! FakeChildRepository || _firestoreUsage != null) {
      _offlineTimer = Timer.periodic(const Duration(minutes: 1), (_) {
        _checkOfflineChildren();
        if (_syncUsageWatches(_children)) notifyListeners();
      });
    }
    _usageByChildId = usesDemoUsage ? _demoUsageByChildId : {};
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
  late final FirestoreParentNotifications? _firestoreNotifications;
  late final FirestoreChildLocation? _firestoreLocation;
  final _eventSubscriptions =
      <String, StreamSubscription<List<ParentNotice>>>{};
  late final SecuritySettings security;
  Timer? _offlineTimer;
  final _locationByChild = <String, ChildLocationProvider>{};

  ChildLocationProvider locationFor(String childId) =>
      _locationByChild.putIfAbsent(childId, () {
        final source = _firestoreLocation;
        if (source == null) {
          return ChildLocationProvider(
            isDemo: _isDemoParent,
            onZoneEvents: (events) => _recordZoneEvents(childId, events),
          );
        }
        return ChildLocationProvider(
          isDemo: false,
          locationUpdates: source.watchLocation(childId),
          zoneUpdates: source.watchZones(childId),
          saveZone: (zone) => source.addZone(childId, zone),
        )..updateCloudHistory(notifications.zoneEventsFor(childId));
      });
  SosAlert? sosFor(String childId) =>
      notifications.latestUnreadSos(childId) ??
      _locationByChild[childId]?.latestSos;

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
  late final DateTime Function() _clock;
  late final FirestoreDashboardUsage? _firestoreUsage;
  late final FirestoreUsageReport? _firestoreReport;
  DateTime? _watchedDay;
  final _dailySubscriptions = <String, StreamSubscription<ChildUsageToday?>>{};
  final _loadingChildren = <String>{};
  final _childrenWithUsageError = <String>{};

  Stream<UsageReport> Function()? reportLoaderFor(String childId) {
    final source = _firestoreReport;
    if (source == null) return null;
    return () => source.watchReport(childId, through: _clock().toLocal());
  }

  String? usageStatusMessageFor(String childId) {
    if (_isLoadingUsage || _loadingChildren.contains(childId)) {
      return 'Đang tải dữ liệu sử dụng…';
    }
    if (_hasUsageError || _childrenWithUsageError.contains(childId)) {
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
    final now = _clock();
    for (final child in _children) {
      // Bản lưu trên máy có lastSeen cũ: đợi server, kẻo báo nhầm khi mở app.
      if (child.fromCache) continue;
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

  void _syncEventWatches(List<ChildProfile> children) {
    final source = _firestoreNotifications;
    if (source == null) return;
    // Firestore lists a new child before the server has saved it; listening
    // that early is denied and the stream never recovers.
    final paired = children.where((child) => child.isPaired).toList();
    final pairedIds = {for (final child in paired) child.id};
    for (final id in _eventSubscriptions.keys.toList()) {
      if (pairedIds.contains(id)) continue;
      unawaited(_eventSubscriptions.remove(id)?.cancel());
      notifications.removeChildEvents(id);
    }
    for (final child in paired) {
      _eventSubscriptions.putIfAbsent(
        child.id,
        () => source
            .watchChild(child.id, child.name)
            .listen(
              (events) {
                notifications.updateChildEvents(child.id, events);
                _locationByChild[child.id]?.updateCloudHistory(
                  notifications.zoneEventsFor(child.id),
                );
              },
              onError: (Object error) {
                debugPrint('Could not watch child events: $error');
                notifications.reportChildEventsError(child.id);
              },
            ),
      );
    }
  }

  bool _syncUsageWatches(List<ChildProfile> children) {
    final source = _firestoreUsage;
    if (source == null) return false;

    final now = _clock().toLocal();
    final day = DateTime(now.year, now.month, now.day);
    final newDay = _watchedDay != day;
    _watchedDay = day;
    final pairedIds = {
      for (final child in children)
        if (child.isPaired) child.id,
    };
    final removedIds = _dailySubscriptions.keys
        .where((id) => newDay || !pairedIds.contains(id))
        .toList();
    for (final id in removedIds) {
      _dailySubscriptions.remove(id)?.cancel();
      _usageByChildId.remove(id);
      _loadingChildren.remove(id);
      _childrenWithUsageError.remove(id);
    }

    final addedIds = pairedIds.difference(_dailySubscriptions.keys.toSet());
    for (final id in addedIds) {
      _loadingChildren.add(id);
      _dailySubscriptions[id] = source
          .watchDay(id, day)
          .listen(
            (usage) {
              _loadingChildren.remove(id);
              _childrenWithUsageError.remove(id);
              if (usage == null) {
                _usageByChildId.remove(id);
              } else {
                _usageByChildId[id] = usage;
                _recordNearLimit(id, usage, day);
              }
              notifyListeners();
            },
            onError: (Object error) {
              debugPrint('watchDay for dashboard failed: $error');
              _loadingChildren.remove(id);
              _childrenWithUsageError.add(id);
              notifyListeners();
            },
          );
    }
    return removedIds.isNotEmpty || addedIds.isNotEmpty;
  }

  void _recordNearLimit(String childId, ChildUsageToday usage, DateTime day) {
    final now = _clock().toLocal();
    if (usage.isFromCache ||
        ChildRequest.dayKey(now) != ChildRequest.dayKey(day)) {
      return;
    }
    final child = _children.where((child) => child.id == childId).firstOrNull;
    final remaining = usage.remainingMinutes;
    final allowed = usage.allowedMinutes;
    if (child == null || remaining == null || allowed == null) return;
    notifications.recordNearLimit(
      childId: childId,
      childName: child.name,
      remainingMinutes: remaining,
      allowedMinutes: allowed,
      now: now,
    );
  }

  void _onData(List<ChildProfile> children) {
    _children = children;
    _syncEventWatches(children);
    security.setChildren(children.map((child) => child.id));
    _syncUsageWatches(children);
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
    for (final subscription in _dailySubscriptions.values) {
      subscription.cancel();
    }
    for (final subscription in _eventSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    notifications.dispose();
    security.dispose();
    for (final location in _locationByChild.values) {
      location.dispose();
    }
    super.dispose();
  }
}
