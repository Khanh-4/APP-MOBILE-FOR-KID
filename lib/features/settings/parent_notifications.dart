import 'package:flutter/foundation.dart';

enum ParentNoticeType {
  nearLimit,
  request,
  sos,
  zoneEntered,
  zoneExited,
  offline,
}

@immutable
class ParentNotice {
  const ParentNotice({
    required this.id,
    required this.type,
    required this.message,
    required this.createdAt,
    this.isRead = false,
  });

  final String id;
  final ParentNoticeType type;
  final String message;
  final DateTime createdAt;
  final bool isRead;

  ParentNotice asRead() => ParentNotice(
    id: id,
    type: type,
    message: message,
    createdAt: createdAt,
    isRead: true,
  );
}

/// Session inbox for FR-16. Incoming IDs keep retries from duplicating alerts.
class ParentNotifications extends ChangeNotifier {
  ParentNotifications({required this.isDemo, DateTime? now}) {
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
      lastSeen: at.subtract(const Duration(minutes: 36)),
      now: at.subtract(const Duration(minutes: 4)),
    );
  }

  final bool isDemo;
  final _byId = <String, ParentNotice>{};
  final _reportedOfflineSessions = <String, DateTime>{};

  int get unreadCount => _byId.values.where((notice) => !notice.isRead).length;

  List<ParentNotice> get notices => _byId.values.toList()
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

  void recordOffline({
    required String childId,
    required String childName,
    required DateTime lastSeen,
    required DateTime now,
  }) {
    final offlineFor = now.difference(lastSeen);
    if (offlineFor <= const Duration(minutes: 30) ||
        _reportedOfflineSessions[childId] == lastSeen) {
      return;
    }
    _reportedOfflineSessions[childId] = lastSeen;
    add(
      ParentNotice(
        id: 'offline:$childId:${lastSeen.microsecondsSinceEpoch}',
        type: ParentNoticeType.offline,
        message: 'Máy của $childName đã mất kết nối hơn 30 phút.',
        createdAt: now,
      ),
    );
  }

  void markRead(String id) {
    final notice = _byId[id];
    if (notice == null || notice.isRead) return;
    _byId[id] = notice.asRead();
    notifyListeners();
  }

  void markAllRead() {
    if (unreadCount == 0) return;
    _byId.updateAll((_, notice) => notice.isRead ? notice : notice.asRead());
    notifyListeners();
  }
}
