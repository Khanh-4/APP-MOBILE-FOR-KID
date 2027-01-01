import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_request.dart';
import 'package:kidtime/features/settings/parent_notifications.dart';
import 'package:kidtime/features/settings/parent_notifications_screen.dart';

void main() {
  test('creates one near-limit alert per child, allowance and day', () {
    final inbox = ParentNotifications(isDemo: false);
    addTearDown(inbox.dispose);
    final now = DateTime(2026, 12, 30, 19);
    void record(int remaining, {int allowance = 60, DateTime? at}) {
      inbox.recordNearLimit(
        childId: 'an',
        childName: 'Bé An',
        remainingMinutes: remaining,
        allowedMinutes: allowance,
        now: at ?? now,
      );
    }

    record(6);
    record(0);
    expect(inbox.notices, isEmpty);
    record(5);
    final alert = inbox.notices.single;
    expect(alert.message, 'Bé An còn 5 phút sử dụng hôm nay.');
    inbox.markRead(alert.id);
    record(4);
    expect(inbox.unreadCount, 0);
    record(5, allowance: 75);
    record(5, at: now.add(const Duration(days: 1)));
    expect(inbox.unreadCount, 2);
  });

  test('adds each confirmed pending request only once', () {
    final inbox = ParentNotifications(isDemo: false);
    addTearDown(inbox.dispose);
    final now = DateTime(2026, 12, 30, 19);
    inbox.recordRequest(
      const ChildRequest(
        id: 'r1',
        childId: 'an',
        type: RequestType.extraTime,
        minutes: 15,
      ),
      'Bé An',
    );
    expect(inbox.notices, isEmpty);
    final request = ChildRequest(
      id: 'r1',
      childId: 'an',
      type: RequestType.extraTime,
      minutes: 15,
      createdAt: now,
    );
    inbox.recordRequest(request, 'Bé An');
    final alert = inbox.notices.single;
    expect(alert.type, ParentNoticeType.request);
    expect(alert.message, 'Bé An xin thêm 15 phút.');
    inbox.markRead(alert.id);
    inbox.recordRequest(request, 'Bé An');
    expect(inbox.unreadCount, 0);
  });

  test('only alerts after 45 minutes and deduplicates the same outage', () {
    final inbox = ParentNotifications(isDemo: false);
    addTearDown(inbox.dispose);
    final lastSeen = DateTime(2026, 12, 17, 10);
    void check(int minutes) {
      inbox.recordOffline(
        childId: 'an',
        childName: 'Bé An',
        lastSeen: lastSeen,
        now: lastSeen.add(Duration(minutes: minutes)),
      );
    }

    check(30);
    check(45);
    expect(inbox.notices, isEmpty);
    check(46);
    check(50);
    expect(inbox.notices.single.type, ParentNoticeType.offline);
    expect(inbox.notices.single.message, contains('hơn 45 phút'));
    expect(inbox.unreadCount, 1);
  });

  testWidgets('puts unread SOS first and marks one or all alerts as read', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 17, 10);
    final inbox = ParentNotifications(isDemo: true, now: now);
    addTearDown(inbox.dispose);
    final alert = ParentNotice(
      id: 'sos-an',
      type: ParentNoticeType.sos,
      message: 'Bé An đã gửi SOS.',
      createdAt: now.subtract(const Duration(minutes: 15)),
    );
    inbox.add(alert);
    inbox.add(alert);
    expect(inbox.notices.first, same(alert));
    expect(inbox.unreadCount, 4);
    await tester.pumpWidget(
      MaterialApp(home: ParentNotificationsScreen(inbox: inbox)),
    );

    await tester.tap(find.text('Chưa đọc (4)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SOS ưu tiên cao'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa đọc (3)'), findsOneWidget);
    expect(find.text('SOS ưu tiên cao'), findsNothing);
    await tester.tap(find.byTooltip('Đánh dấu tất cả đã đọc'));
    await tester.pumpAndSettle();
    expect(inbox.unreadCount, 0);
    expect(find.text('Không có thông báo chưa đọc'), findsOneWidget);
    await tester.tap(find.text('Tất cả'));
    await tester.pumpAndSettle();
    expect(find.text('Yêu cầu mới'), findsOneWidget);
  });
}
