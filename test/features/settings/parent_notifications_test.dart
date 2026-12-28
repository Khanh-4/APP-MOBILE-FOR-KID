import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/settings/parent_notifications.dart';
import 'package:kidtime/features/settings/parent_notifications_screen.dart';

void main() {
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
