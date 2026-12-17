import 'dart:async';

import '../models/child_request.dart';

/// Yêu cầu của con: xin thêm giờ (FR-11) và xin dùng app mới (FR-12).
/// Người phụ trách: Hợp (phía phụ huynh); máy con chỉ dùng hai lệnh `send…`.
///
/// Duyệt một yêu cầu ghi kết quả vào luật của con trong cùng một lần ghi:
/// - xin thêm giờ: cộng vào `rules.bonus` của hôm nay;
/// - xin app mới: thêm tên gói vào `rules.approvedApps`.
abstract interface class RequestRepository {
  /// Các yêu cầu đang chờ của một con, mới nhất trước.
  Stream<List<ChildRequest>> watchPending(String childId);

  /// Máy con gửi yêu cầu xin thêm [minutes] phút.
  Future<void> sendExtraTime({
    required String childId,
    required int minutes,
    required String reason,
  });

  /// Máy con xin dùng app vừa cài.
  Future<void> sendNewApp({
    required String childId,
    required String packageName,
    String? appName,
  });

  /// Phụ huynh đồng ý. [now] quyết định ngày được cộng giờ (mặc định: hôm
  /// nay). Ném [RequestAlreadyHandled] nếu yêu cầu đã được xử lý.
  Future<void> approve(ChildRequest request, {DateTime? now});

  /// Phụ huynh từ chối. Ném [RequestAlreadyHandled] nếu đã được xử lý.
  Future<void> deny(ChildRequest request);
}

/// Yêu cầu đã được duyệt hoặc từ chối trước đó (ví dụ bố và mẹ cùng bấm).
class RequestAlreadyHandled implements Exception {
  const RequestAlreadyHandled(this.requestId);

  final String requestId;

  @override
  String toString() => 'RequestAlreadyHandled($requestId)';
}

/// Bản giả trong bộ nhớ, dùng trong test.
class FakeRequestRepository implements RequestRepository {
  /// [now] (truyền là `now:`) cố định giờ gửi và ngày được cộng giờ.
  FakeRequestRepository({List<ChildRequest> seed = const [], this._now}) {
    for (final r in seed) {
      _requests[r.id] = r;
    }
  }

  final DateTime? _now;
  final _requests = <String, ChildRequest>{};
  final _changes = StreamController<String>.broadcast();
  int _nextId = 1;

  /// `rules.bonus` theo từng con: (ngày, số phút).
  final bonus = <String, ({String date, int minutes})>{};

  /// `rules.approvedApps` theo từng con.
  final approvedApps = <String, Set<String>>{};

  /// Gán thì lần duyệt/từ chối tiếp theo ném lỗi này.
  Object? nextError;

  ChildRequest? requestOf(String id) => _requests[id];

  List<ChildRequest> get all => _requests.values.toList();

  List<ChildRequest> _pending(String childId) {
    final list = _requests.values
        .where((r) => r.childId == childId && r.isPending)
        .toList();
    list.sort(compareNewestFirst);
    return list;
  }

  @override
  Stream<List<ChildRequest>> watchPending(String childId) {
    StreamSubscription<String>? forward;
    late final StreamController<List<ChildRequest>> controller;
    controller = StreamController<List<ChildRequest>>(
      onListen: () {
        controller.add(_pending(childId));
        forward = _changes.stream
            .where((id) => id == childId)
            .listen((_) => controller.add(_pending(childId)));
      },
      onCancel: () {
        forward?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> sendExtraTime({
    required String childId,
    required int minutes,
    required String reason,
  }) async {
    _add(
      ChildRequest(
        id: 'r${_nextId++}',
        childId: childId,
        type: RequestType.extraTime,
        minutes: minutes,
        reason: reason,
        createdAt: _now ?? DateTime.now(),
      ),
    );
  }

  @override
  Future<void> sendNewApp({
    required String childId,
    required String packageName,
    String? appName,
  }) async {
    _add(
      ChildRequest(
        id: 'r${_nextId++}',
        childId: childId,
        type: RequestType.newApp,
        packageName: packageName,
        appName: appName,
        createdAt: _now ?? DateTime.now(),
      ),
    );
  }

  @override
  Future<void> approve(ChildRequest request, {DateTime? now}) async {
    final current = _checkPending(request);
    final day = ChildRequest.dayKey(now ?? _now ?? DateTime.now());
    switch (current.type) {
      case RequestType.extraTime:
        final old = bonus[current.childId];
        final kept = old != null && old.date == day ? old.minutes : 0;
        bonus[current.childId] = (
          date: day,
          minutes: kept + (current.minutes ?? 0),
        );
      case RequestType.newApp:
        (approvedApps[current.childId] ??= {}).add(current.packageName!);
    }
    _resolve(current, RequestStatus.approved);
  }

  @override
  Future<void> deny(ChildRequest request) async {
    _resolve(_checkPending(request), RequestStatus.denied);
  }

  ChildRequest _checkPending(ChildRequest request) {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
    final current = _requests[request.id];
    if (current == null || !current.isPending) {
      throw RequestAlreadyHandled(request.id);
    }
    return current;
  }

  void _resolve(ChildRequest request, RequestStatus status) {
    _add(request.copyWith(status: status, resolvedAt: _now ?? DateTime.now()));
  }

  void _add(ChildRequest request) {
    _requests[request.id] = request;
    _changes.add(request.childId);
  }

  Future<void> dispose() => _changes.close();
}

/// Mới nhất trước; yêu cầu chưa có giờ server (vừa gửi) coi như mới nhất.
int compareNewestFirst(ChildRequest a, ChildRequest b) {
  final at = a.createdAt, bt = b.createdAt;
  if (at == null && bt == null) return a.id.compareTo(b.id);
  if (at == null) return -1;
  if (bt == null) return 1;
  return bt.compareTo(at);
}
