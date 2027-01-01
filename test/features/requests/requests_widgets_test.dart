import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/local/device_store.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/models/child_request.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/data/repositories/request_repository.dart';
import 'package:kidtime/features/child/extra_time_request_form.dart';
import 'package:kidtime/features/requests/child_request_sender.dart';
import 'package:kidtime/features/requests/requests_button.dart';
import 'package:kidtime/features/requests/requests_provider.dart';
import 'package:kidtime/features/requests/requests_screen.dart';
import 'package:provider/provider.dart';

void main() {
  const an = ChildProfile(
    id: 'a',
    parentUid: 'p1',
    name: 'Bé An',
    birthYear: 2016,
    avatar: 'cat',
    deviceUid: 'd1',
  );

  ({FakeChildRepository children, FakeRequestRepository requests}) repos({
    List<ChildRequest> seed = const [],
  }) => (
    children: FakeChildRepository(seed: const [an]),
    requests: FakeRequestRepository(
      seed: seed,
      now: DateTime(2026, 12, 17, 10),
    ),
  );

  Future<void> pumpDashboardBar(
    WidgetTester tester,
    ({FakeChildRepository children, FakeRequestRepository requests}) r,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => RequestsProvider(
          children: r.children,
          requests: r.requests,
          parentUid: 'p1',
        ),
        child: MaterialApp(
          home: Scaffold(
            appBar: AppBar(actions: const [RequestsButton()]),
            body: const Text('dashboard'),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('bell shows the count; approving adds time for today', (
    tester,
  ) async {
    final r = repos(
      seed: [
        ChildRequest(
          id: 'r1',
          childId: 'a',
          type: RequestType.extraTime,
          minutes: 30,
          reason: 'Làm bài tập',
          createdAt: DateTime(2026, 12, 17, 9, 55),
        ),
      ],
    );
    await pumpDashboardBar(tester, r);

    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.byTooltip('Yêu cầu của con'));
    await tester.pumpAndSettle();
    expect(find.text('Bé An xin thêm 30 phút'), findsOneWidget);
    expect(find.text('Lý do: Làm bài tập'), findsOneWidget);
    expect(find.text('🐱'), findsOneWidget);

    await tester.tap(find.text('Đồng ý'));
    await tester.pumpAndSettle();

    expect(r.requests.bonus['a'], (date: '2026-12-17', minutes: 30));
    expect(find.text('Đã cho Bé An thêm 30 phút hôm nay.'), findsOneWidget);
    expect(find.text('Không có yêu cầu nào đang chờ.'), findsOneWidget);
  });

  testWidgets('denying a new app leaves the rules untouched', (tester) async {
    final r = repos(
      seed: const [
        ChildRequest(
          id: 'r1',
          childId: 'a',
          type: RequestType.newApp,
          packageName: 'com.zing.zalo',
          appName: 'Zalo',
        ),
      ],
    );
    await pumpDashboardBar(tester, r);
    await tester.tap(find.byTooltip('Yêu cầu của con'));
    await tester.pumpAndSettle();

    expect(find.text('Bé An muốn dùng Zalo'), findsOneWidget);
    expect(find.text('com.zing.zalo'), findsOneWidget);
    await tester.tap(find.text('Từ chối'));
    await tester.pumpAndSettle();

    expect(r.requests.requestOf('r1')!.status, RequestStatus.denied);
    expect(r.requests.approvedApps, isEmpty);
    expect(find.text('Đã từ chối yêu cầu của Bé An.'), findsOneWidget);
  });

  testWidgets('a request sent by the child pops up on the dashboard', (
    tester,
  ) async {
    final r = repos();
    await pumpDashboardBar(tester, r);
    expect(find.text('1'), findsNothing);

    await r.requests.sendExtraTime(childId: 'a', minutes: 15, reason: 'x');
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Bé An xin thêm 15 phút'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('Xem'));
    await tester.pumpAndSettle();
    expect(find.byType(RequestsScreen), findsOneWidget);
  });

  testWidgets('the new request notice hides by itself', (tester) async {
    final r = repos();
    await pumpDashboardBar(tester, r);

    await r.requests.sendExtraTime(childId: 'a', minutes: 15, reason: 'x');
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Bé An xin thêm 15 phút'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Bé An xin thêm 15 phút'), findsNothing);
    // Yêu cầu vẫn còn chờ duyệt ở chuông.
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('the child\'s form sends the request for the paired child', (
    tester,
  ) async {
    final requests = FakeRequestRepository();
    await tester.pumpWidget(
      Provider(
        create: (_) => ChildRequestSender(
          requests: requests,
          deviceStore: MemoryDeviceStore(pairedChildId: 'a'),
        ),
        child: const MaterialApp(home: Scaffold(body: ExtraTimeRequestForm())),
      ),
    );

    await tester.tap(find.text('30 phút'));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    final sent = requests.all.single;
    expect(sent.childId, 'a');
    expect(sent.minutes, 30);
    expect(sent.reason, ExtraTimeRequestForm.reasonOptions[1]);
  });

  testWidgets('the form goes back to compose if sending fails', (tester) async {
    await tester.pumpWidget(
      Provider(
        create: (_) => ChildRequestSender(
          requests: FakeRequestRepository(),
          // Máy chưa liên kết: gửi sẽ lỗi.
          deviceStore: MemoryDeviceStore(),
        ),
        child: const MaterialApp(home: Scaffold(body: ExtraTimeRequestForm())),
      ),
    );

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.textContaining('Chưa gửi được'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
  });

  test('timeAgo', () {
    final now = DateTime(2026, 12, 17, 10);
    expect(RequestsScreen.timeAgo(null, now), 'Vừa xong');
    expect(
      RequestsScreen.timeAgo(now.subtract(const Duration(minutes: 5)), now),
      '5 phút trước',
    );
    expect(
      RequestsScreen.timeAgo(now.subtract(const Duration(hours: 3)), now),
      '3 giờ trước',
    );
    expect(
      RequestsScreen.timeAgo(DateTime(2026, 12, 15, 8, 5), now),
      '15/12 08:05',
    );
  });
}
