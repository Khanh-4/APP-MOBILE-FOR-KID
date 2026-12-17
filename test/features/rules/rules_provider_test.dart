import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_rules.dart';
import 'package:kidtime/data/repositories/rules_repository.dart';
import 'package:kidtime/features/rules/rules_provider.dart';

void main() {
  const existing = ChildRules(
    dailyLimitMin: {1: 120},
    appLimits: {'com.google.android.youtube': 30},
    appNames: {'com.google.android.youtube': 'YouTube'},
  );

  late FakeRulesRepository repo;
  late RulesProvider provider;

  setUp(() async {
    repo = FakeRulesRepository(seed: {'c1': existing});
    provider = RulesProvider(repository: repo, childId: 'c1');
    await pumpEventQueue();
  });

  tearDown(() async {
    provider.dispose();
    await repo.dispose();
  });

  test('loads the saved rules as the draft', () {
    expect(provider.isLoading, isFalse);
    expect(provider.draft, existing);
    expect(provider.isDirty, isFalse);
  });

  test('edits change the draft only until saved', () async {
    provider.setDailyLimit(DateTime.saturday, 180);
    provider.blockApp('com.roblox.client', 'Roblox');

    expect(provider.isDirty, isTrue);
    expect(repo.rulesOf('c1'), existing);

    final ok = await provider.save();

    expect(ok, isTrue);
    expect(provider.isDirty, isFalse);
    expect(repo.rulesOf('c1').dailyLimitMin, {1: 120, 6: 180});
    expect(repo.rulesOf('c1').blockedApps, {'com.roblox.client'});
    expect(repo.rulesOf('c1').appName('com.roblox.client'), 'Roblox');
  });

  test('setting all days at once and clearing them', () {
    provider.setDailyLimitForAllDays(90);
    expect(provider.draft.dailyLimitMin, {for (var d = 1; d <= 7; d++) d: 90});

    provider.setDailyLimit(3, null);
    expect(provider.draft.dailyLimitMin.containsKey(3), isFalse);

    provider.setDailyLimitForAllDays(null);
    expect(provider.draft.dailyLimitMin, isEmpty);
  });

  test('removing an app limit keeps its name while it is still blocked', () {
    provider.blockApp('com.google.android.youtube', 'YouTube');
    provider.removeAppLimit('com.google.android.youtube');

    expect(provider.draft.appLimits, isEmpty);
    expect(provider.draft.appName('com.google.android.youtube'), 'YouTube');

    provider.unblockApp('com.google.android.youtube');
    expect(provider.draft.appNames, isEmpty);
  });

  test('schedules can be added, edited and removed', () {
    const sleep = RuleSchedule(
      name: 'Giờ ngủ',
      days: {1, 2, 3, 4, 5, 6, 7},
      start: '21:30',
      end: '06:30',
    );
    provider.addSchedule(sleep);
    provider.updateSchedule(0, sleep.copyWith(start: '22:00'));

    expect(provider.draft.schedules.single.start, '22:00');

    provider.removeSchedule(0);
    expect(provider.draft.schedules, isEmpty);
  });

  test('discard goes back to the saved rules', () {
    provider.setAppLimit('com.zing.zalo', 'Zalo', 15);
    provider.discard();

    expect(provider.draft, existing);
    expect(provider.isDirty, isFalse);
  });

  test('a failed save keeps the draft and reports an error', () async {
    provider.setDailyLimit(2, 60);
    repo.nextSaveError = StateError('offline');

    final ok = await provider.save();

    expect(ok, isFalse);
    expect(provider.errorMessage, isNotNull);
    expect(provider.isDirty, isTrue);
  });

  test('remote changes do not overwrite unsaved edits', () async {
    provider.setDailyLimit(2, 60);

    await repo.saveRules('c1', const ChildRules(dailyLimitMin: {1: 30}));
    await pumpEventQueue();

    expect(provider.saved.dailyLimitMin, {1: 30});
    expect(provider.draft.dailyLimitMin, {1: 120, 2: 60});
  });
}
