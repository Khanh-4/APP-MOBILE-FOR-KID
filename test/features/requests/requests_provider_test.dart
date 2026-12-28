import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/models/child_request.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/data/repositories/request_repository.dart';
import 'package:kidtime/features/requests/requests_provider.dart';

void main() {
  late FakeChildRepository children;
  late FakeRequestRepository requests;
  late RequestsProvider provider;

  setUp(() async {
    children = FakeChildRepository(
      seed: const [
        ChildProfile(
          id: 'a',
          parentUid: 'p1',
          name: 'Bé An',
          birthYear: 2016,
          deviceUid: 'device-a',
        ),
        ChildProfile(
          id: 'b',
          parentUid: 'p1',
          name: 'Bé Bình',
          birthYear: 2019,
          deviceUid: 'device-b',
        ),
        ChildProfile(
          id: 'x',
          parentUid: 'p2',
          name: 'Bé Khác',
          birthYear: 2018,
        ),
      ],
    );
    requests = FakeRequestRepository(
      seed: [
        ChildRequest(
          id: 'old',
          childId: 'a',
          type: RequestType.extraTime,
          minutes: 15,
          createdAt: DateTime(2026, 12, 17, 9),
        ),
        ChildRequest(
          id: 'other-parent',
          childId: 'x',
          type: RequestType.extraTime,
          minutes: 60,
          createdAt: DateTime(2026, 12, 17, 9),
        ),
      ],
      now: DateTime(2026, 12, 17, 10),
    );
    provider = RequestsProvider(
      children: children,
      requests: requests,
      parentUid: 'p1',
    );
    await pumpEventQueue();
  });

  tearDown(() async {
    provider.dispose();
    await requests.dispose();
  });

  test('collects pending requests of this parent\'s children only', () {
    expect(provider.isLoading, isFalse);
    expect(provider.count, 1);
    expect(provider.pending.single.child.name, 'Bé An');
  });

  test('new requests show up newest first and are announced', () async {
    final announced = <String>[];
    provider.arrivals.listen((item) => announced.add(item.child.name));

    await requests.sendNewApp(
      childId: 'b',
      packageName: 'com.zing.zalo',
      appName: 'Zalo',
    );
    await pumpEventQueue();

    expect(provider.count, 2);
    expect(provider.pending.first.request.appLabel, 'Zalo');
    expect(provider.pending.first.child.name, 'Bé Bình');
    // Yêu cầu có sẵn lúc mở không được báo lại, chỉ yêu cầu mới.
    expect(announced, ['Bé Bình']);
  });

  test('approve adds the bonus and removes the request', () async {
    final item = provider.pending.single;

    final ok = await provider.approve(item.request);
    await pumpEventQueue();

    expect(ok, isTrue);
    expect(provider.count, 0);
    expect(requests.bonus['a'], (date: '2026-12-17', minutes: 15));
  });

  test('a request handled elsewhere gives a clear message', () async {
    final item = provider.pending.single;
    await requests.deny(item.request);

    final ok = await provider.approve(item.request);

    expect(ok, isFalse);
    expect(provider.errorMessage, contains('đã được xử lý'));
    provider.clearError();
    expect(provider.errorMessage, isNull);
  });

  test('a network error keeps the request and reports it', () async {
    final item = provider.pending.single;
    requests.nextError = StateError('offline');

    final ok = await provider.deny(item.request);
    await pumpEventQueue();

    expect(ok, isFalse);
    expect(provider.errorMessage, contains('Kiểm tra mạng'));
    expect(provider.count, 1);
    expect(provider.isBusy(item.request.id), isFalse);
  });

  test('a child added while the app is open is watched once paired', () async {
    // Firestore đưa hồ sơ mới vào danh sách TRƯỚC khi server lưu xong. Nghe
    // yêu cầu lúc đó bị từ chối, và luồng bị từ chối thì tắt hẳn.
    final list = StreamController<List<ChildProfile>>();
    final repository = _DenyUnsavedChild();
    final fresh = RequestsProvider(
      children: _StreamedChildren(list.stream),
      requests: repository,
      parentUid: 'p1',
    );
    addTearDown(() async {
      fresh.dispose();
      await repository.dispose();
      await list.close();
    });
    const chi = ChildProfile(
      id: 'c',
      parentUid: 'p1',
      name: 'Bé Chi',
      birthYear: 2017,
    );

    list.add(const [chi]);
    await pumpEventQueue();
    expect(fresh.errorMessage, isNull);

    repository.savedOnServer = true;
    list.add([chi.copyWith(deviceUid: 'device-c')]);
    await pumpEventQueue();
    await repository.sendExtraTime(childId: 'c', minutes: 30, reason: '');
    await pumpEventQueue();

    expect(fresh.errorMessage, isNull);
    expect(fresh.pending.single.child.name, 'Bé Chi');
  });
}

class _StreamedChildren extends FakeChildRepository {
  _StreamedChildren(this._stream);

  final Stream<List<ChildProfile>> _stream;

  @override
  Stream<List<ChildProfile>> watchChildren(String parentUid) => _stream;
}

/// Như Security Rules thật: chưa có hồ sơ con trên server thì từ chối đọc.
class _DenyUnsavedChild extends FakeRequestRepository {
  bool savedOnServer = false;

  @override
  Stream<List<ChildRequest>> watchPending(String childId) => savedOnServer
      ? super.watchPending(childId)
      : Stream.error(StateError('permission-denied'));
}
