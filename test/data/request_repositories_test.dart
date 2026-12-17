import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_request.dart';
import 'package:kidtime/data/repositories/firestore_child_repository.dart';
import 'package:kidtime/data/repositories/firestore_request_repository.dart';
import 'package:kidtime/data/repositories/request_repository.dart';
import 'package:kidtime/domain/rule_engine.dart';

void main() {
  group('ChildRequest', () {
    test('fromMap reads both request types and drops broken ones', () {
      final time = ChildRequest.fromMap('r1', 'c1', {
        'type': 'extra_time',
        'minutes': 30.0,
        'reason': 'Làm bài tập',
        'status': 'pending',
      });
      expect(time!.type, RequestType.extraTime);
      expect(time.minutes, 30);
      expect(time.isPending, isTrue);

      final app = ChildRequest.fromMap('r2', 'c1', {
        'type': 'new_app',
        'packageName': 'com.zing.zalo',
        'status': 'approved',
      });
      expect(app!.appLabel, 'com.zing.zalo');
      expect(app.status, RequestStatus.approved);

      expect(ChildRequest.fromMap('x', 'c1', {'type': 'other'}), isNull);
      expect(ChildRequest.fromMap('x', 'c1', {'type': 'extra_time'}), isNull);
      expect(ChildRequest.fromMap('x', 'c1', {'type': 'new_app'}), isNull);
    });

    test('toMap leaves out fields of the other type', () {
      const request = ChildRequest(
        id: 'r1',
        childId: 'c1',
        type: RequestType.extraTime,
        minutes: 15,
        reason: 'Gọi cho bạn',
      );
      expect(request.toMap(), {
        'type': 'extra_time',
        'minutes': 15,
        'reason': 'Gọi cho bạn',
        'status': 'pending',
      });
    });

    test('dayKey uses the rule engine date format', () {
      expect(ChildRequest.dayKey(DateTime(2026, 3, 7, 23, 59)), '2026-03-07');
    });
  });

  group('FirestoreRequestRepository', () {
    late FakeFirebaseFirestore db;
    late FirestoreRequestRepository repo;
    final day = DateTime(2026, 12, 17, 20);

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreRequestRepository(firestore: db);
    });

    Future<ChildRequest> sendAndRead({int minutes = 30}) async {
      await repo.sendExtraTime(
        childId: 'c1',
        minutes: minutes,
        reason: 'Làm bài tập',
      );
      final pending = await repo.watchPending('c1').first;
      return pending.first;
    }

    Future<Map<String, dynamic>> rulesDoc() async =>
        (await db.doc('children/c1/rules/current').get()).data() ?? {};

    test('the child sends a request and the parent sees it pending', () async {
      final request = await sendAndRead();

      expect(request.minutes, 30);
      expect(request.reason, 'Làm bài tập');
      final raw = await db.doc('children/c1/requests/${request.id}').get();
      expect(raw.data()!['createdAt'], isA<Timestamp>());
    });

    test('approving extra time adds to today\'s bonus', () async {
      await db.doc('children/c1/rules/current').set({
        'dailyLimitMin': {'mon': 60},
        'bonus': {'date': '2026-12-17', 'minutes': 15},
      });
      final request = await sendAndRead(minutes: 30);

      await repo.approve(request, now: day);

      final rules = await rulesDoc();
      expect(rules['bonus'], {'date': '2026-12-17', 'minutes': 45});
      // Các trường luật khác vẫn giữ nguyên.
      expect(rules['dailyLimitMin'], {'mon': 60});
      expect(await repo.watchPending('c1').first, isEmpty);
      final raw = await db.doc('children/c1/requests/${request.id}').get();
      expect(raw.data()!['status'], 'approved');

      // Rule engine của máy con đọc được bonus này.
      final parsed = Rules.fromMap(rules);
      expect(parsed.bonusDate, '2026-12-17');
      expect(parsed.bonusMinutes, 45);
    });

    test('a bonus from another day is replaced, not added to', () async {
      await db.doc('children/c1/rules/current').set({
        'bonus': {'date': '2026-12-16', 'minutes': 60},
      });
      final request = await sendAndRead(minutes: 15);

      await repo.approve(request, now: day);

      expect((await rulesDoc())['bonus'], {
        'date': '2026-12-17',
        'minutes': 15,
      });
    });

    test('approving a new app adds it to approvedApps once', () async {
      await repo.sendNewApp(
        childId: 'c1',
        packageName: 'com.zing.zalo',
        appName: 'Zalo',
      );
      await repo.sendNewApp(childId: 'c1', packageName: 'com.zing.zalo');
      final pending = await repo.watchPending('c1').first;
      expect(pending.first.appLabel, anyOf('Zalo', 'com.zing.zalo'));

      for (final request in pending) {
        await repo.approve(request, now: day);
      }

      expect((await rulesDoc())['approvedApps'], ['com.zing.zalo']);
    });

    test('deny changes only the status; handling twice throws', () async {
      final request = await sendAndRead();

      await repo.deny(request);

      expect(await rulesDoc(), isEmpty);
      await expectLater(
        repo.approve(request, now: day),
        throwsA(isA<RequestAlreadyHandled>()),
      );
      await expectLater(
        repo.deny(request),
        throwsA(isA<RequestAlreadyHandled>()),
      );
    });
  });

  group('FakeRequestRepository', () {
    test('mirrors the Firestore behaviour', () async {
      final repo = FakeRequestRepository(now: DateTime(2026, 12, 17));
      await repo.sendExtraTime(childId: 'c1', minutes: 15, reason: 'a');
      await repo.sendExtraTime(childId: 'c1', minutes: 30, reason: 'b');
      final pending = await repo.watchPending('c1').first;

      for (final r in pending) {
        await repo.approve(r);
      }

      expect(repo.bonus['c1'], (date: '2026-12-17', minutes: 45));
      expect(
        () => repo.deny(pending.first),
        throwsA(isA<RequestAlreadyHandled>()),
      );
      await repo.dispose();
    });
  });

  test('FirestoreChildRepository stores the chosen avatar', () async {
    final db = FakeFirebaseFirestore();
    final children = FirestoreChildRepository(firestore: db);

    final an = await children.addChild(
      parentUid: 'p1',
      name: 'Bé An',
      birthYear: 2016,
      avatar: 'cat',
    );
    await children.addChild(parentUid: 'p1', name: 'Bé Bình', birthYear: 2019);

    expect(an.avatar, 'cat');
    final list = await children.watchChildren('p1').first;
    expect(
      {for (final c in list) c.name: c.avatar},
      {'Bé An': 'cat', 'Bé Bình': null},
    );
  });
}
