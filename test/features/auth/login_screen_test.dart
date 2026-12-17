import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/app_user.dart';
import 'package:kidtime/data/repositories/fake_auth_repository.dart';
import 'package:kidtime/features/auth/auth_state_provider.dart';
import 'package:kidtime/features/auth/login_screen.dart';
import 'package:provider/provider.dart';

void main() {
  late FakeAuthRepository repo;

  Future<AuthStateProvider> pumpLogin(WidgetTester tester) async {
    final provider = AuthStateProvider(repository: repo);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();
    return provider;
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  setUp(() => repo = FakeAuthRepository());

  testWidgets('validates the form before calling Firebase', (tester) async {
    await pumpLogin(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();

    expect(find.text('Nhập email'), findsOneWidget);
    expect(find.text('Nhập mật khẩu'), findsOneWidget);
  });

  testWidgets('registers a new parent account', (tester) async {
    final provider = await pumpLogin(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Đăng ký'));
    await tester.pump();
    expect(find.text('Tạo tài khoản phụ huynh'), findsOneWidget);

    await tester.enterText(field('Tên của bạn'), 'Mẹ An');
    await tester.enterText(field('Email'), 'me.an@kid.vn');
    await tester.enterText(field('Mật khẩu'), 'secret1');
    await tester.enterText(field('Nhập lại mật khẩu'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.pumpAndSettle();

    expect(
      provider.user,
      isA<AppUser>()
          .having((u) => u.email, 'email', 'me.an@kid.vn')
          .having((u) => u.displayName, 'displayName', 'Mẹ An'),
    );
  });

  testWidgets('rejects a confirmation that does not match', (tester) async {
    final provider = await pumpLogin(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Đăng ký'));
    await tester.pump();
    await tester.enterText(field('Tên của bạn'), 'Mẹ An');
    await tester.enterText(field('Email'), 'me.an@kid.vn');
    await tester.enterText(field('Mật khẩu'), 'secret1');
    await tester.enterText(field('Nhập lại mật khẩu'), 'secret2');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.pump();

    expect(find.text('Mật khẩu nhập lại không khớp'), findsOneWidget);
    expect(provider.user, isNull);
  });

  testWidgets('shows the error from Firebase on a wrong password', (
    tester,
  ) async {
    await pumpLogin(tester);

    await tester.enterText(field('Email'), 'nobody@kid.vn');
    await tester.enterText(field('Mật khẩu'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pumpAndSettle();

    expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);
  });

  testWidgets('sends a password reset email from the dialog', (tester) async {
    await pumpLogin(tester);

    await tester.enterText(field('Email'), 'me@kid.vn');
    await tester.tap(find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();
    expect(find.text('Đặt lại mật khẩu'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Gửi'));
    await tester.pumpAndSettle();

    expect(repo.sentPasswordResets, ['me@kid.vn']);
    expect(
      find.textContaining('Đã gửi email đặt lại mật khẩu'),
      findsOneWidget,
    );
  });
}
