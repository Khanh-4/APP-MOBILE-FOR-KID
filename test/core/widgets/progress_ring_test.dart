import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/core/widgets/progress_ring.dart';

void main() {
  testWidgets('renders its child at the requested size', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: ProgressRing(
            progress: 1.5, // ngoài khoảng: phải được kẹp, không lỗi
            size: 120,
            strokeWidth: 10,
            color: Colors.orange,
            trackColor: Colors.grey,
            child: Text('35'),
          ),
        ),
      ),
    );

    expect(find.text('35'), findsOneWidget);
    expect(tester.getSize(find.byType(ProgressRing)), const Size(120, 120));
  });
}
