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
  Stream<List<ChildProfile>> watchChildren(String parentUid) async* {
    List<ChildProfile> ofParent(List<ChildProfile> all) =>
        List.unmodifiable(all.where((c) => c.parentUid == parentUid));

    yield ofParent(_children);
    yield* _changes.stream.map(ofParent);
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
