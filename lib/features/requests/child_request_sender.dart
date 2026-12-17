import '../../data/local/device_store.dart';
import '../../data/repositories/request_repository.dart';

/// Gửi yêu cầu từ máy con (FR-11, FR-12; người phụ trách: Hợp).
///
/// Đăng ký một lần ở `app.dart`, phía trên `MaterialApp`, nên dùng được ở cả
/// trang chính lẫn màn khóa của con. `childId` lấy từ [DeviceStore] (lưu khi
/// liên kết QR), nên nơi gọi không cần biết máy đang thuộc hồ sơ nào.
class ChildRequestSender {
  ChildRequestSender({required this._requests, required this._deviceStore});

  final RequestRepository _requests;
  final DeviceStore _deviceStore;

  /// Ném [StateError] nếu máy này chưa liên kết với hồ sơ con nào.
  Future<void> sendExtraTime({required int minutes, required String reason}) {
    return _withChild(
      (childId) => _requests.sendExtraTime(
        childId: childId,
        minutes: minutes,
        reason: reason,
      ),
    );
  }

  /// Dành cho FR-12 (Khánh): khi phát hiện app mới cài thì gọi hàm này.
  Future<void> sendNewApp({required String packageName, String? appName}) {
    return _withChild(
      (childId) => _requests.sendNewApp(
        childId: childId,
        packageName: packageName,
        appName: appName,
      ),
    );
  }

  Future<void> _withChild(Future<void> Function(String childId) send) async {
    final childId = await _deviceStore.pairedChildId();
    if (childId == null) {
      throw StateError('Máy này chưa liên kết với hồ sơ con nào.');
    }
    await send(childId);
  }
}
