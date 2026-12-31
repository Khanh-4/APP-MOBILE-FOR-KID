import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/child_request.dart';
import '../location/child_location_provider.dart';

enum ParentNoticeType {
  nearLimit,
  request,
  sos,
  zoneEntered,
  zoneExited,
  offline,
  permissionLost,
  permissionRestored,
}

@immutable
class ParentNotice {
  const ParentNotice({
    required this.id,
    required this.type,
    required this.message,
    required this.createdAt,
    this.isRead = false,
    this.sosAlert,
    this.zoneEvent,
  });

  final String id;
  final ParentNoticeType type;
  final String message;
  final DateTime createdAt;
  final bool isRead;
  final SosAlert? sosAlert;
  final SafeZoneEvent? zoneEvent;

  ParentNotice asRead() => ParentNotice(
    id: id,
    type: type,
    message: message,
    createdAt: createdAt,
    isRead: true,
    sosAlert: sosAlert,
    zoneEvent: zoneEvent,
  );
}

/// Combines Firestore events with notices calculated locally for FR-16.
class ParentNotifications extends ChangeNotifier {
  ParentNotifications({required this.isDemo, DateTime? now, this.markSeen}) {
    if (!isDemo) return;
    final at = now ?? DateTime.now();
    add(
      ParentNotice(
        id: 'demo-near-limit',
        type: ParentNoticeType.nearLimit,
        message: 'Bé An còn 5 phút dùng YouTube.',
        createdAt: at.subtract(const Duration(minutes: 2)),
      ),
    );
    add(
      ParentNotice(
        id: 'demo-request',
        type: ParentNoticeType.request,
        message: 'Bé An xin thêm 15 phút để xem YouTube.',
        createdAt: at.subtract(const Duration(minutes: 6)),
      ),
    );
    recordOffline(
      childId: 'demo-offline',
      childName: 'Bé An',
      lastSeen: at.subtract(const Duration(minutes: 50)),
      now: at.subtract(const Duration(minutes: 4)),
    );
  }

  final bool isDemo;
  final Future<void> Function(List<String> paths)? markSeen;
  static const offlineThreshold = Duration(minutes: 45);
  final _byId = <String, ParentNotice>{};
  final _cloudByChild = <String, List<ParentNotice>>{};
  final _childrenWithError = <String>{};
  final _reportedOfflineSessions = <String, DateTime>{};
  bool _hasWriteError = false;
  bool _disposed = false;

  String? get syncError => _hasWriteError
      ? 'Không lưu được trạng thái đã đọc. Thử lại.'
      : _childrenWithError.isNotEmpty
      ? 'Không tải được một số thông báo.'
      : null;

  Iterable<ParentNotice> get _allNotices sync* {
    yield* _byId.values;
    for (final notices in _cloudByChild.values) {
      yield* notices;
    }
  }

  int get unreadCount => _allNotices.where((notice) => !notice.isRead).length;

  SosAlert? latestUnreadSos(String childId) {
    SosAlert? latest;
    for (final notice in _cloudByChild[childId] ?? const <ParentNotice>[]) {
      final alert = notice.sosAlert;
      if (!notice.isRead &&
          alert != null &&
          (latest == null || alert.sentAt.isAfter(latest.sentAt))) {
        latest = alert;
      }
    }
    return latest;
  }

  List<SafeZoneEvent> zoneEventsFor(String childId) => [
    for (final notice in _cloudByChild[childId] ?? const <ParentNotice>[])
      ?notice.zoneEvent,
  ]..sort((a, b) => b.at.compareTo(a.at));

  List<ParentNotice> get notices => _allNotices.toList()
    ..sort((a, b) {
      final aUrgent = a.type == ParentNoticeType.sos && !a.isRead;
      final bUrgent = b.type == ParentNoticeType.sos && !b.isRead;
      if (aUrgent != bUrgent) return aUrgent ? -1 : 1;
      final byTime = b.createdAt.compareTo(a.createdAt);
      return byTime == 0 ? b.id.compareTo(a.id) : byTime;
    });

  void add(ParentNotice notice) {
    if (_byId.containsKey(notice.id)) return;
    _byId[notice.id] = notice;
    notifyListeners();
  }

  void recordNearLimit({
    required String childId,
    required String childName,
    required int remainingMinutes,
    required int allowedMinutes,
    required DateTime now,
  }) {
    if (remainingMinutes < 1 || remainingMinutes > 5) return;
    add(
      ParentNotice(
        id: 'near-limit:$childId:${ChildRequest.dayKey(now)}:$allowedMinutes',
        type: ParentNoticeType.nearLimit,
        message: '$childName còn $remainingMinutes phút sử dụng hôm nay.',
        createdAt: now,
      ),
    );
  }

  void recordRequest(ChildRequest request, String childName) {
    final at = request.createdAt;
    if (isDemo || !request.isPending || at == null) return;
    final message = switch (request.type) {
      RequestType.extraTime => '$childName xin thêm ${request.minutes} phút.',
      RequestType.newApp => '$childName muốn dùng ${request.appLabel}.',
    };
    add(
      ParentNotice(
        id: 'request:${request.childId}:${request.id}',
        type: ParentNoticeType.request,
        message: message,
        createdAt: at,
      ),
    );
  }

  void updateChildEvents(String childId, List<ParentNotice> notices) {
    _cloudByChild[childId] = notices;
    _childrenWithError.remove(childId);
    notifyListeners();
  }

  void reportChildEventsError(String childId) {
    if (_childrenWithError.add(childId)) notifyListeners();
  }

  void removeChildEvents(String childId) {
    final removed = _cloudByChild.remove(childId);
    final clearedError = _childrenWithError.remove(childId);
    if (removed != null || clearedError) notifyListeners();
  }

  void recordOffline({
    required String childId,
    required String childName,
    required DateTime lastSeen,
    required DateTime now,
  }) {
    final offlineFor = now.difference(lastSeen);
    if (offlineFor <= offlineThreshold ||
        _reportedOfflineSessions[childId] == lastSeen) {
      return;
    }
    _reportedOfflineSessions[childId] = lastSeen;
    add(
      ParentNotice(
        id: 'offline:$childId:${lastSeen.microsecondsSinceEpoch}',
        type: ParentNoticeType.offline,
        message:
            'Máy của $childName đã mất kết nối hơn ${offlineThreshold.inMinutes} phút.',
        createdAt: now,
      ),
    );
  }

  void markRead(String id) {
    final notice = _allNotices.where((notice) => notice.id == id).firstOrNull;
    if (notice == null || notice.isRead) return;
    if (!_byId.containsKey(id)) {
      unawaited(_markCloudRead([id]));
      return;
    }
    _byId[id] = notice.asRead();
    notifyListeners();
  }

  void markAllRead() {
    if (unreadCount == 0) return;
    final cloudIds = [
      for (final notices in _cloudByChild.values)
        for (final notice in notices)
          if (!notice.isRead) notice.id,
    ];
    unawaited(_markCloudRead(cloudIds));
    _byId.updateAll((_, notice) => notice.isRead ? notice : notice.asRead());
    notifyListeners();
  }

  Future<void> _markCloudRead(List<String> paths) async {
    final write = markSeen;
    if (paths.isEmpty || write == null) return;
    var failed = false;
    try {
      await write(paths);
    } catch (error) {
      debugPrint('Could not update the read state of child events: $error');
      failed = true;
    }
    if (_disposed || _hasWriteError == failed) return;
    _hasWriteError = failed;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
