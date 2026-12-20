import '../../domain/daily_allowance.dart';
import '../../domain/rule_engine.dart';
import '../../native/native_bridge.dart';

/// Dữ liệu trang chính máy con: tên trẻ và quỹ thời gian hôm nay (FR-05).
/// Tính bằng [ChildToday.fromRules] từ luật trên Firestore và số phút mà
/// service native đếm; [demo] chỉ còn dùng trong test.
class ChildToday {
  const ChildToday({
    required this.childName,
    required this.allowance,
    this.hasDailyLimit = true,
    this.paused = false,
  });

  final String childName;
  final DailyAllowance allowance;

  /// false: hôm nay phụ huynh chưa đặt giới hạn tổng, [allowance] chỉ còn
  /// ý nghĩa ở số phút đã dùng và danh sách app.
  final bool hasDailyLimit;

  /// Phụ huynh đang bấm Tạm dừng.
  final bool paused;

  /// Gộp luật [rules] với số phút [usage] của hôm nay ([now]).
  ///
  /// Phải khớp với [RuleEngine.decide] (cũng là `RuleEngine.kt`): nếu màn
  /// hình nói "còn 5 phút" mà service đã khoá thì con sẽ thấy app nói dối.
  /// [appNames]: package → tên dễ đọc; package không có tên thì hiện package.
  factory ChildToday.fromRules({
    required String childName,
    required Rules rules,
    required UsageToday usage,
    required Map<String, String> appNames,
    required DateTime now,
  }) {
    final dailyLimit = rules.dailyLimitMin[now.weekday];
    final bonus = rules.bonusDate == isoDate(now) ? rules.bonusMinutes : 0;
    return ChildToday(
      childName: childName,
      allowance: DailyAllowance(
        limitMinutes: dailyLimit ?? 0,
        usedMinutes: usage.totalMinutes,
        bonusMinutes: bonus,
        apps: [
          for (final MapEntry(key: pkg, value: limit)
              in rules.appLimits.entries)
            AppAllowance(
              appName: appNames[pkg] ?? pkg,
              usedMinutes: usage.appMinutes[pkg] ?? 0,
              limitMinutes: limit + bonus,
            ),
        ],
      ),
      hasDailyLimit: dailyLimit != null,
      paused: rules.paused,
    );
  }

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

/// `yyyy-MM-dd` theo giờ máy, cùng dạng `bonus.date` phụ huynh ghi.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
