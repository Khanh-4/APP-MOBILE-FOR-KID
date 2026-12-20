import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/repositories/child_device_repository.dart';
import 'package:kidtime/data/repositories/firestore_child_device_repository.dart';
import 'package:kidtime/domain/rule_engine.dart';

void main() {
  group('deviceRulesFrom', () {
    test('keeps only rule-engine fields and adds paused', () {
      final rules = deviceRulesFrom({
        'dailyLimitMin': {'mon': 60},
        'appLimits': {'com.google.android.youtube': 30},
        'blockedApps': ['com.tiktok'],
        'schedules': [
          {
            'name': 'Ngủ',
            'days': [1, 2],
            'start': '21:00',
            'end': '06:30',
          },
        ],
        'bonus': {'date': '2026-12-20', 'minutes': 15},
        'approvedApps': ['org.khanacademy'],
        'appNames': {'com.tiktok': 'TikTok'},
        'updatedAt': Timestamp.now(),
      }, paused: true);

      expect(rules.keys, unorderedEquals([...deviceRuleFields, 'paused']));
      expect(rules['paused'], isTrue);
      expect(rules, isNot(contains('updatedAt')));
      expect(rules, isNot(contains('appNames')));
    });

    test('the result goes through the MethodChannel codec', () {
      // Timestamp làm StandardMessageCodec ném lỗi; Map đã lọc thì không.
      final rules = deviceRulesFrom({
        'dailyLimitMin': {'mon': 60},
        'updatedAt': Timestamp.now(),
      }, paused: false);
      expect(
        () => const StandardMessageCodec().encodeMessage(rules),
        returnsNormally,
      );
    });

    test('no rules document means only paused', () {
      expect(deviceRulesFrom(null, paused: false), {'paused': false});
    });

    test('the rule engine reads what parents save', () {
      final rules = Rules.fromMap(
        deviceRulesFrom({
          'dailyLimitMin': {'sat': 120},
          'bonus': {'date': '2026-12-19', 'minutes': 20},
        }, paused: true),
      );
      expect(rules.dailyLimitMin, {DateTime.saturday: 120});
      expect(rules.bonusDate, '2026-12-19');
      expect(rules.bonusMinutes, 20);
      expect(rules.paused, isTrue);
    });
  });

  group('FirestoreChildDeviceRepository', () {
    late FakeFirebaseFirestore db;
    late FirestoreChildDeviceRepository repo;

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreChildDeviceRepository(firestore: db);
    });

    DocumentReference<Map<String, dynamic>> child() =>
        db.collection('children').doc('c1');
    DocumentReference<Map<String, dynamic>> rulesDoc() =>
        child().collection('rules').doc('current');

    test('combines rules/current with paused from the child', () async {
      await child().set({'parentUid': 'p1', 'paused': false});
      await rulesDoc().set({
        'dailyLimitMin': {'mon': 90},
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final rules = await repo.watchDeviceRules('c1').first;
      expect(rules, {
        'dailyLimitMin': {'mon': 90},
        'paused': false,
      });
    });

    test('emits again when the parent pauses or approves extra time', () async {
      await child().set({'parentUid': 'p1', 'paused': false});
      await rulesDoc().set({
        'dailyLimitMin': {'mon': 90},
      });
      final seen = <Map<String, Object?>>[];
      final sub = repo.watchDeviceRules('c1').listen(seen.add);
      Future<void> settle() => Future<void>.delayed(Duration.zero);

      await settle();
      expect(seen.last['paused'], isFalse);

      await child().update({'paused': true});
      await settle();
      expect(seen.last['paused'], isTrue);

      await rulesDoc().update({
        'bonus': {'date': '2026-12-20', 'minutes': 15},
      });
      await settle();
      expect(seen.last['bonus'], {'date': '2026-12-20', 'minutes': 15});
      await sub.cancel();
    });

    test('a child without rules yet still gets paused', () async {
      await child().set({'parentUid': 'p1', 'paused': true});
      expect(await repo.watchDeviceRules('c1').first, {'paused': true});
    });

    test('a missing child document emits nothing', () async {
      // Không có hồ sơ con thì không biết cờ Tạm dừng: native giữ luật cũ.
      await rulesDoc().set({
        'dailyLimitMin': {'sun': 60},
      });
      final seen = <Map<String, Object?>>[];
      final sub = repo.watchDeviceRules('c1').listen(seen.add);
      await Future<void>.delayed(Duration.zero);
      expect(seen, isEmpty);
      await sub.cancel();
    });

    test('profile has the child name and readable app names', () async {
      await child().set({'parentUid': 'p1', 'name': 'Bin'});
      await rulesDoc().set({
        'appNames': {'com.google.android.youtube': 'YouTube', 'bad': 3},
      });
      final seen = <ChildProfile>[];
      final sub = repo.watchProfile('c1').listen(seen.add);
      await Future<void>.delayed(Duration.zero);
      expect(
        seen.last,
        const ChildProfile(
          name: 'Bin',
          appNames: {'com.google.android.youtube': 'YouTube'},
        ),
      );
      await sub.cancel();
    });

    test('profile without rules still has the name', () async {
      await child().set({'parentUid': 'p1', 'name': 'Bin'});
      final profile = await repo.watchProfile('c1').first;
      expect(profile.name, 'Bin');
      expect(profile.appNames, isEmpty);
    });
  });
}
