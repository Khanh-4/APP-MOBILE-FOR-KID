import '../../domain/daily_allowance.dart';

/// Dữ liệu trang chính máy con: tên trẻ và quỹ thời gian hôm nay.
/// Hiện là dữ liệu giả ([demo]); sau này lấy từ service native (FR-05)
/// và luật trên Firestore.
class ChildToday {
  const ChildToday({required this.childName, required this.allowance});

  final String childName;
  final DailyAllowance allowance;

  static const demo = ChildToday(
    childName: 'An',
    allowance: DailyAllowance(
      limitMinutes: 120,
      usedMinutes: 85,
      apps: [
        AppAllowance(appName: 'YouTube', usedMinutes: 42, limitMinutes: 45),
        AppAllowance(appName: 'Minecraft', usedMinutes: 18, limitMinutes: 30),
      ],
    ),
  );
}
