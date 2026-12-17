import 'package:shared_preferences/shared_preferences.dart';

/// Thông tin lưu trên chính máy này (shared_preferences; người phụ trách: Hợp).
///
/// Hiện chỉ lưu máy này đã liên kết với hồ sơ con nào (FR-03), để lần sau
/// mở app không phải quét QR lại.
abstract interface class DeviceStore {
  Future<String?> pairedChildId();
  Future<void> savePairedChildId(String childId);
  Future<void> clearPairing();
}

class SharedPrefsDeviceStore implements DeviceStore {
  static const _pairedChildKey = 'pairedChildId';

  final _prefs = SharedPreferencesAsync();

  @override
  Future<String?> pairedChildId() => _prefs.getString(_pairedChildKey);

  @override
  Future<void> savePairedChildId(String childId) =>
      _prefs.setString(_pairedChildKey, childId);

  @override
  Future<void> clearPairing() => _prefs.remove(_pairedChildKey);
}

/// Bản trong bộ nhớ, dùng trong test.
class MemoryDeviceStore implements DeviceStore {
  MemoryDeviceStore({String? pairedChildId}) : _childId = pairedChildId;

  String? _childId;

  @override
  Future<String?> pairedChildId() async => _childId;

  @override
  Future<void> savePairedChildId(String childId) async => _childId = childId;

  @override
  Future<void> clearPairing() async => _childId = null;
}
