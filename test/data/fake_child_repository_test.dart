import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';

void main() {
  const parent = 'p1';
  const seed = [
    ChildProfile(id: 'a', parentUid: parent, name: 'An', birthYear: 2016),
    ChildProfile(id: 'b', parentUid: 'other', name: 'Bình', birthYear: 2018),
  ];

  late FakeChildRepository repo;

  setUp(() => repo = FakeChildRepository(seed: seed));
  tearDown(() => repo.dispose());

  test('watchChildren only emits children of the given parent', () async {
    final first = await repo.watchChildren(parent).first;

    expect(first.map((c) => c.id), ['a']);
  });

  test(
    'setPaused emits an updated list without mutating the old one',
    () async {
      final emissions = <List<ChildProfile>>[];
      final sub = repo.watchChildren(parent).listen(emissions.add);
      await pumpEventQueue();

      await repo.setPaused(childId: 'a', paused: true);
      await pumpEventQueue();

      expect(emissions, hasLength(2));
      expect(emissions.first.single.paused, isFalse);
      expect(emissions.last.single.paused, isTrue);
      await sub.cancel();
    },
  );

  test('setPaused throws for an unknown child', () {
    expect(
      () => repo.setPaused(childId: 'missing', paused: true),
      throwsArgumentError,
    );
  });
}
