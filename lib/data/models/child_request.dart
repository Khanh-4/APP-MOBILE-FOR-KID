import 'package:flutter/foundation.dart';

/// Loại yêu cầu máy con gửi lên (docs/04-data-model.md, `type`).
enum RequestType {
  /// FR-11: xin thêm giờ.
  extraTime('extra_time'),

  /// FR-12: xin dùng app mới cài.
  newApp('new_app');

  const RequestType(this.value);

  /// Giá trị lưu trên Firestore.
  final String value;

  static RequestType? parse(Object? raw) {
    for (final type in values) {
      if (type.value == raw) return type;
    }
    return null;
  }
}

enum RequestStatus {
  pending('pending'),
  approved('approved'),
  denied('denied');

  const RequestStatus(this.value);

  final String value;

  static RequestStatus parse(Object? raw) {
    for (final status in values) {
      if (status.value == raw) return status;
    }
    return pending;
  }
}

/// Một yêu cầu của con, tương ứng `children/{childId}/requests/{id}`
/// (FR-11, FR-12; người phụ trách: Hợp).
@immutable
class ChildRequest {
  const ChildRequest({
    required this.id,
    required this.childId,
    required this.type,
    this.minutes,
    this.packageName,
    this.appName,
    this.reason = '',
    this.status = RequestStatus.pending,
    this.createdAt,
    this.resolvedAt,
  });

  final String id;
  final String childId;
  final RequestType type;

  /// Số phút xin thêm (chỉ với [RequestType.extraTime]).
  final int? minutes;

  /// App xin dùng (chỉ với [RequestType.newApp]).
  final String? packageName;
  final String? appName;

  final String reason;
  final RequestStatus status;

  /// `null` trong chốc lát sau khi gửi, khi server chưa gán giờ.
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  bool get isPending => status == RequestStatus.pending;

  /// Tên app để hiển thị: tên thân thiện nếu có, không thì tên gói.
  String get appLabel =>
      (appName?.isNotEmpty ?? false) ? appName! : (packageName ?? 'app mới');

  /// Map để ghi lên Firestore khi máy con gửi yêu cầu (không gồm id, thời
  /// gian: repository tự thêm `createdAt` bằng giờ server).
  Map<String, Object?> toMap() => {
    'type': type.value,
    'minutes': ?minutes,
    'packageName': ?packageName,
    'appName': ?appName,
    'reason': reason,
    'status': status.value,
  };

  /// Đọc từ Firestore; trả về `null` nếu document hỏng (thiếu loại, thiếu số
  /// phút...) để giao diện bỏ qua thay vì lỗi cả danh sách.
  static ChildRequest? fromMap(
    String id,
    String childId,
    Map<String, Object?> data, {
    DateTime? createdAt,
    DateTime? resolvedAt,
  }) {
    final type = RequestType.parse(data['type']);
    if (type == null) return null;
    final minutes = data['minutes'];
    final packageName = data['packageName'];
    final appName = data['appName'];
    final reason = data['reason'];
    final request = ChildRequest(
      id: id,
      childId: childId,
      type: type,
      minutes: minutes is num ? minutes.toInt() : null,
      packageName: packageName is String ? packageName : null,
      appName: appName is String ? appName : null,
      reason: reason is String ? reason : '',
      status: RequestStatus.parse(data['status']),
      createdAt: createdAt,
      resolvedAt: resolvedAt,
    );
    final valid = switch (type) {
      RequestType.extraTime => (request.minutes ?? 0) > 0,
      RequestType.newApp => request.packageName?.isNotEmpty ?? false,
    };
    return valid ? request : null;
  }

  ChildRequest copyWith({RequestStatus? status, DateTime? resolvedAt}) {
    return ChildRequest(
      id: id,
      childId: childId,
      type: type,
      minutes: minutes,
      packageName: packageName,
      appName: appName,
      reason: reason,
      status: status ?? this.status,
      createdAt: createdAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  /// Khóa ngày `yyyy-MM-dd` dùng cho `rules.bonus.date`, cùng định dạng với
  /// rule engine (lib/domain/rule_engine.dart).
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is ChildRequest &&
      other.id == id &&
      other.childId == childId &&
      other.type == type &&
      other.minutes == minutes &&
      other.packageName == packageName &&
      other.appName == appName &&
      other.reason == reason &&
      other.status == status &&
      other.createdAt == createdAt &&
      other.resolvedAt == resolvedAt;

  @override
  int get hashCode => Object.hash(
    id,
    childId,
    type,
    minutes,
    packageName,
    appName,
    reason,
    status,
    createdAt,
    resolvedAt,
  );

  @override
  String toString() =>
      'ChildRequest($id, ${type.value}, ${status.value}, '
      'minutes: $minutes, app: $packageName)';
}
