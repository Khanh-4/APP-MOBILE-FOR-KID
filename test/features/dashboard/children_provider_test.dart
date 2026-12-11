import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/repositories/child_repository.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/features/dashboard/children_provider.dart';
import 'package:mocktail/mocktail.dart';

class _MockChildRepository extends Mock implements ChildRepository {}

void main() {
  const child = ChildProfile(
    id: 'a',
    parentUid: 'p1',
    name: 'An',
    birthYear: 2016,
    deviceName: 'Phone',
  );

  test('starts loading, then exposes children from the repository', () async {
    final repo = FakeChildRepository(seed: const [child]);
    final provider = ChildrenProvider(repository: repo, parentUid: 'p1');

    expect(provider.isLoading, isTrue);
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.children, [child]);
    provider.dispose();
    await repo.dispose();
  });

  test('togglePause flips paused through the repository', () async {
    final repo = FakeChildRepository(seed: const [child]);
    final provider = ChildrenProvider(repository: repo, parentUid: 'p1');
    await pumpEventQueue();

    await provider.togglePause(provider.children.single);
    await pumpEventQueue();

    expect(provider.children.single.paused, isTrue);
    provider.dispose();
    await repo.dispose();
  });

  test('shows an error message when the stream fails', () async {
    final repo = _MockChildRepository();
    when(() => repo.watchChildren(any()))
        .thenAnswer((_) => Stream.error(StateError('offline')));

    final provider = ChildrenProvider(repository: repo, parentUid: 'p1');
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.errorMessage, isNotNull);
    provider.dispose();
  });

  test('shows an error message when togglePause fails', () async {
    final repo = _MockChildRepository();
    when(() => repo.watchChildren(any()))
        .thenAnswer((_) => Stream.value(const [child]));
    when(
      () => repo.setPaused(
        childId: any(named: 'childId'),
        paused: any(named: 'paused'),
      ),
    ).thenThrow(StateError('denied'));

    final provider = ChildrenProvider(repository: repo, parentUid: 'p1');
    await pumpEventQueue();
    await provider.togglePause(child);

    expect(provider.errorMessage, isNotNull);
    provider.dispose();
  });
}
