import '../models/child_profile.dart';

/// Hợp đồng truy cập dữ liệu trẻ. Giao diện và Provider chỉ phụ thuộc vào
/// interface này, nên đổi từ [FakeChildRepository] sang bản Firestore sau này
/// không phải sửa màn hình.
///
/// Dùng `Stream` để khớp với `snapshots()` realtime của Firestore.
abstract interface class ChildRepository {
  /// Danh sách con của một phụ huynh, phát lại mỗi khi dữ liệu đổi.
  Stream<List<ChildProfile>> watchChildren(String parentUid);

  /// FR-10: bật/tắt tạm dừng máy con.
  Future<void> setPaused({required String childId, required bool paused});
}
