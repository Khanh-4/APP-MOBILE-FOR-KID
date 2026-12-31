import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_rules.dart';
import 'package:kidtime/data/models/pair_code.dart';
import 'package:kidtime/data/repositories/firestore_child_repository.dart';
import 'package:kidtime/data/repositories/firestore_pairing_repository.dart';
import 'package:kidtime/data/repositories/firestore_rules_repository.dart';
import 'package:kidtime/data/repositories/pairing_repository.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  group('FirestoreChildRepository', () {
    late FirestoreChildRepository repo;

    setUp(() => repo = FirestoreChildRepository(firestore: db));

    test(
      'addChild writes children/{id} and watch returns only own children',
      () async {
        final an = await repo.addChild(
          parentUid: 'p1',
          name: ' Bé An ',
          birthYear: 2016,
        );
        await repo.addChild(parentUid: 'p2', name: 'Bé Khác', birthYear: 2017);

        final doc = await db.collection('children').doc(an.id).get();
        expect(doc.data(), containsPair('parentUid', 'p1'));
        expect(doc.data(), containsPair('name', 'Bé An'));
        expect(doc.data(), containsPair('paused', false));

        final children = await repo.watchChildren('p1').first;
        expect(children.map((c) => c.name), ['Bé An']);
        expect(children.single.isPaired, isFalse);
      },
    );

    test('setPaused updates the paused field', () async {
      final an = await repo.addChild(
        parentUid: 'p1',
        name: 'An',
        birthYear: 2016,
      );

      await repo.setPaused(childId: an.id, paused: true);

      final children = await repo.watchChildren('p1').first;
      expect(children.single.paused, isTrue);
    });

    test('fromDocument converts Timestamp and tolerates bad fields', () {
      final child = FirestoreChildRepository.fromDocument('c1', {
        'parentUid': 'p1',
        'name': 'An',
        'birthYear': 2016.0,
        'deviceUid': 'd1',
        'deviceName': 'Samsung A15',
        'batteryLevel': 'full',
        'lastSeen': Timestamp.fromDate(DateTime(2026, 12, 17, 9)),
      });

      expect(child.birthYear, 2016);
      expect(child.batteryLevel, isNull);
      expect(child.lastSeen, DateTime(2026, 12, 17, 9));
      expect(child.isPaired, isTrue);
    });
  });

  group('FirestoreRulesRepository', () {
    late FirestoreRulesRepository repo;
    DocumentReference<Map<String, dynamic>> rulesDoc(String id) =>
        db.collection('children').doc(id).collection('rules').doc('current');

    setUp(() => repo = FirestoreRulesRepository(firestore: db));

    test('emits empty rules when nothing is saved yet', () async {
      expect(await repo.watchRules('c1').first, ChildRules.empty);
    });

    test('save replaces rule fields but keeps the approved bonus', () async {
      await rulesDoc('c1').set({
        'appLimits': {'old.app': 10},
        'bonus': {'date': '2026-12-17', 'minutes': 15},
      });

      const rules = ChildRules(
        dailyLimitMin: {1: 60},
        appLimits: {'com.google.android.youtube': 30},
      );
      await repo.saveRules('c1', rules);

      final data = (await rulesDoc('c1').get()).data()!;
      expect(data['appLimits'], {'com.google.android.youtube': 30});
      expect(data['dailyLimitMin'], {'mon': 60});
      expect(data['bonus'], {'date': '2026-12-17', 'minutes': 15});
      expect(await repo.watchRules('c1').first, rules);
    });
  });

  group('FirestorePairingRepository', () {
    late FirestorePairingRepository repo;

    setUp(() async {
      repo = FirestorePairingRepository(firestore: db);
      await db.collection('children').doc('c1').set({
        'parentUid': 'p1',
        'name': 'An',
        'birthYear': 2016,
      });
    });

    test('pairing another device keeps the rules and usage history', () async {
      final child = db.collection('children').doc('c1');
      await child.update({'deviceUid': 'old', 'deviceName': 'Samsung A15'});
      final rules = {
        'blockedApps': ['com.zhiliaoapp.musically'],
      };
      await child.collection('rules').doc('current').set(rules);
      await child.collection('usage').doc('2026-12-30').set({'totalMin': 90});

      final code = await repo.createCode(parentUid: 'p1', childId: 'c1');
      expect(
        await repo.isPairedWith(childId: 'c1', deviceUid: 'old'),
        isTrue,
        reason: 'creating a code must not unlink the old device',
      );
      final claimed = await repo.claimCode(
        code: code.code,
        deviceUid: 'new',
        deviceName: 'Xiaomi',
      );
      await repo.completePairing(claimed);

      final data = (await child.get()).data()!;
      expect(data['deviceUid'], 'new');
      expect(data['deviceName'], 'Xiaomi');
      expect(data['name'], 'An');
      expect(await repo.isPairedWith(childId: 'c1', deviceUid: 'old'), isFalse);
      expect(
        (await child.collection('rules').doc('current').get()).data(),
        rules,
      );
      final usage = await child.collection('usage').doc('2026-12-30').get();
      expect(usage.data(), {'totalMin': 90});
    });

    test('full pairing flow assigns the device and deletes the code', () async {
      final code = await repo.createCode(parentUid: 'p1', childId: 'c1');
      expect(PairCode.parse(code.code), code.code);
      expect(
        (await db.collection('pairCodes').doc(code.code).get()).exists,
        isTrue,
      );

      final claimed = await repo.claimCode(
        code: code.code,
        deviceUid: 'device-1',
        deviceName: 'Samsung A15',
      );
      expect(claimed.childId, 'c1');
      final seen = await repo.watchCode(code.code).first;
      expect(seen?.deviceUid, 'device-1');

      await repo.completePairing(seen!);

      final child = (await db.collection('children').doc('c1').get()).data()!;
      expect(child['deviceUid'], 'device-1');
      expect(child['deviceName'], 'Samsung A15');
      expect(await repo.watchCode(code.code).first, isNull);
      expect(
        await repo.isPairedWith(childId: 'c1', deviceUid: 'device-1'),
        isTrue,
      );
      expect(
        await repo.isPairedWith(childId: 'c1', deviceUid: 'other'),
        isFalse,
      );
    });

    test('claiming an unknown code fails with notFound', () async {
      expect(
        () => repo.claimCode(code: 'ZZZZZZ', deviceUid: 'd', deviceName: 'x'),
        throwsA(
          isA<PairingFailure>().having(
            (f) => f.error,
            'error',
            PairingError.notFound,
          ),
        ),
      );
    });

    test('claiming an expired code fails with expired', () async {
      await db.collection('pairCodes').doc('OLD234').set({
        'parentUid': 'p1',
        'childId': 'c1',
        'expiresAt': Timestamp.fromDate(
          DateTime.now().subtract(const Duration(minutes: 1)),
        ),
      });

      expect(
        () => repo.claimCode(code: 'OLD234', deviceUid: 'd', deviceName: 'x'),
        throwsA(
          isA<PairingFailure>().having(
            (f) => f.error,
            'error',
            PairingError.expired,
          ),
        ),
      );
    });

    test('a code can only be claimed once', () async {
      final code = await repo.createCode(parentUid: 'p1', childId: 'c1');
      await repo.claimCode(code: code.code, deviceUid: 'd1', deviceName: 'A');

      expect(
        () => repo.claimCode(code: code.code, deviceUid: 'd2', deviceName: 'B'),
        throwsA(
          isA<PairingFailure>().having(
            (f) => f.error,
            'error',
            PairingError.alreadyUsed,
          ),
        ),
      );
    });
  });
}
