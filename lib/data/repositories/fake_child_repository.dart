import 'dart:async';

import '../models/child_profile.dart';
import 'child_repository.dart';

/// Bản giả lưu trong bộ nhớ, dùng khi chưa nối Firebase và trong test.
class FakeChildRepository implements ChildRepository {
  FakeChildRepository({List<ChildProfile>? seed})
    : _children = List.unmodifiable(seed ?? demoChildren());

  /// Phụ huynh mẫu, dùng tạm cho tới khi có đăng nhập (FR-01).
  static const demoParentUid = 'demo-parent';

  static List<ChildProfile> demoChildren() => [
    ChildProfile(
      id: 'child-an',
      parentUid: demoParentUid,
      name: 'Bé An',
      birthYear: 2016,
      deviceName: 'Samsung A15',
      batteryLevel: 76,
      lastSeen: DateTime(2026, 12, 11, 9, 30),
    ),
    const ChildProfile(
      id: 'child-binh',
      parentUid: demoParentUid,
      name: 'Bé Bình',
      birthYear: 2019,
    ),
  ];

  List<ChildProfile> _children;
  final _changes = StreamController<List<ChildProfile>>.broadcast();

  @override
  Stream<List<ChildProfile>> watchChildren(String parentUid) {
    List<ChildProfile> ofParent(List<ChildProfile> all) =>
        List.unmodifiable(all.where((c) => c.parentUid == parentUid));

    // Nghe _changes ngay lúc subscribe (không chờ như async*) để không lỡ
    // thay đổi xảy ra liền sau đó.
    StreamSubscription<List<ChildProfile>>? forward;
    late final StreamController<List<ChildProfile>> controller;
    controller = StreamController<List<ChildProfile>>(
      onListen: () {
        controller.add(ofParent(_children));
        forward = _changes.stream.map(ofParent).listen(controller.add);
      },
      // Không trả Future của cancel(): Stream.first sẽ chờ nó và làm treo
      // testWidgets (Future đó hoàn tất ngoài vùng thời gian giả).
      onCancel: () {
        forward?.cancel();
      },
    );
    return controller.stream;
  }

  int _nextId = 1;

  @override
  Future<ChildProfile> addChild({
    required String parentUid,
    required String name,
    required int birthYear,
    String? avatar,
  }) async {
    final child = ChildProfile(
      id: 'fake-child-${_nextId++}',
      parentUid: parentUid,
      name: name.trim(),
      birthYear: birthYear,
      avatar: avatar,
    );
    _children = List.unmodifiable([..._children, child]);
    _changes.add(_children);
    return child;
  }

  /// Giả lập máy con liên kết xong (dùng trong test luồng QR).
  void markPaired(String childId, {required String deviceUid, String? name}) {
    _children = List.unmodifiable([
      for (final c in _children)
        c.id == childId
            ? c.copyWith(deviceUid: deviceUid, deviceName: name)
            : c,
    ]);
    _changes.add(_children);
  }

  @override
  Future<void> setPaused({
    required String childId,
    required bool paused,
  }) async {
    if (!_children.any((c) => c.id == childId)) {
      throw ArgumentError.value(childId, 'childId', 'Không tìm thấy trẻ');
    }
    _children = List.unmodifiable([
      for (final c in _children)
        c.id == childId ? c.copyWith(paused: paused) : c,
    ]);
    _changes.add(_children);
  }

  Future<void> dispose() => _changes.close();
}
