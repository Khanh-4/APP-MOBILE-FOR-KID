import '../models/child_profile.dart';

/// Hợp đồng truy cập dữ liệu trẻ. Giao diện và Provider chỉ phụ thuộc vào
/// interface này: chạy thật dùng [FirestoreChildRepository], test dùng
/// [FakeChildRepository].
///
/// Dùng `Stream` để khớp với `snapshots()` realtime của Firestore.
abstract interface class ChildRepository {
  /// Danh sách con của một phụ huynh, phát lại mỗi khi dữ liệu đổi.
  Stream<List<ChildProfile>> watchChildren(String parentUid);

  /// FR-03: tạo hồ sơ con mới (chưa liên kết máy). [avatar] là khóa trong
  /// `ChildAvatars`, có thể bỏ trống.
  Future<ChildProfile> addChild({
    required String parentUid,
    required String name,
    required int birthYear,
    String? avatar,
  });

  /// FR-10: bật/tắt tạm dừng máy con.
  Future<void> setPaused({required String childId, required bool paused});
}
