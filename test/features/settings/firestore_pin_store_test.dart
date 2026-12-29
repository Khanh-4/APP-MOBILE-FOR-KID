import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/settings/firestore_pin_store.dart';
import 'package:kidtime/features/settings/pin_verifier.dart';

void main() {
  test('verifies PIN records written by the earlier Firestore build', () async {
    const legacy =
        r'v1$3$00112233445566778899aabbccddeeff$'
        'b7f5f05f3f27600b06146cbc615993c7ca5bd5930ac7bfa132d48f9f0596823d';
    expect(await PinVerifier.matches('1357', legacy), isTrue);
    expect(await PinVerifier.matches('1358', legacy), isFalse);
  });

  test(
    'rotates the PIN for paired children without replacing other rules',
    () async {
      final db = FakeFirebaseFirestore();
      final store = FirestorePinStore(db);
      final currentRules = db.doc('children/a/rules/current');
      await currentRules.set({'paused': true});

      final initial = await PinVerifier.create('135792');
      expect(await PinVerifier.matches('135792', initial), isTrue);
      expect(await PinVerifier.matches('135793', initial), isFalse);
      await store.save(
        uid: 'parent',
        children: ['a'],
        previous: null,
        verifier: initial,
      );
      expect(await store.readChildPin('a'), initial);

      final updated = await PinVerifier.create('246813');
      await store.save(
        uid: 'parent',
        children: ['a'],
        previous: initial,
        verifier: updated,
      );
      await store.syncChildren('parent', {'b'});
      expect(await store.readChildPin('a'), updated);
      expect(await store.readChildPin('b'), updated);
      expect((await currentRules.get()).data(), {'paused': true});
      await expectLater(
        store.save(
          uid: 'parent',
          children: ['a'],
          previous: initial,
          verifier: initial,
        ),
        throwsStateError,
      );
      expect(await store.readChildPin('a'), updated);
    },
  );
}
