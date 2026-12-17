import 'package:shared_preferences/shared_preferences.dart';

/// Vai trò của máy này (FR-02).
enum DeviceRole { parent, child }

/// Thông tin lưu trên chính máy này (shared_preferences; người phụ trách: Hợp).
///
/// - Vai trò đã chọn (FR-02), để lần sau mở app vào thẳng màn của vai trò đó.
/// - Máy con đã liên kết với hồ sơ nào (FR-03), để không phải quét QR lại.
abstract interface class DeviceStore {
  Future<DeviceRole?> role();
  Future<void> saveRole(DeviceRole role);
  Future<void> clearRole();

  Future<String?> pairedChildId();
  Future<void> savePairedChildId(String childId);
  Future<void> clearPairing();
}

/// Vai trò để mở app: vai trò đã lưu; máy đã liên kết từ bản cũ (chưa lưu
/// vai trò) thì coi là máy con; còn lại `null` = hỏi người dùng.
Future<DeviceRole?> startupRole(DeviceStore store) async {
  final saved = await store.role();
  if (saved != null) return saved;
  return await store.pairedChildId() != null ? DeviceRole.child : null;
}

class SharedPrefsDeviceStore implements DeviceStore {
  static const _roleKey = 'deviceRole';
  static const _pairedChildKey = 'pairedChildId';

  final _prefs = SharedPreferencesAsync();

  @override
  Future<DeviceRole?> role() async {
    final raw = await _prefs.getString(_roleKey);
    return DeviceRole.values.where((r) => r.name == raw).firstOrNull;
  }

  @override
  Future<void> saveRole(DeviceRole role) =>
      _prefs.setString(_roleKey, role.name);

  @override
  Future<void> clearRole() => _prefs.remove(_roleKey);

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
  MemoryDeviceStore({String? pairedChildId, this._role})
    : _childId = pairedChildId;

  String? _childId;
  DeviceRole? _role;

  @override
  Future<DeviceRole?> role() async => _role;

  @override
  Future<void> saveRole(DeviceRole role) async => _role = role;

  @override
  Future<void> clearRole() async => _role = null;

  @override
  Future<String?> pairedChildId() async => _childId;

  @override
  Future<void> savePairedChildId(String childId) async => _childId = childId;

  @override
  Future<void> clearPairing() async => _childId = null;
}
