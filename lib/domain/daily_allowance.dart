import 'dart:math' as math;

/// Thời gian của một ứng dụng trong ngày. [limitMinutes] null nghĩa là
/// ứng dụng không bị giới hạn riêng (chỉ tính vào tổng của ngày).
class AppAllowance {
  const AppAllowance({
    required this.appName,
    required this.usedMinutes,
    this.limitMinutes,
  });

  final String appName;
  final int usedMinutes;
  final int? limitMinutes;

  bool get hasLimit => limitMinutes != null;

  /// Số phút còn lại, không âm; null khi không có giới hạn riêng.
  int? get remainingMinutes {
    final limit = limitMinutes;
    return limit == null ? null : math.max(0, limit - usedMinutes);
  }

  bool get isExhausted => remainingMinutes == 0;
}

/// Quỹ thời gian dùng máy trong một ngày của trẻ (FR-05, FR-07).
/// Thuần Dart, bất biến: muốn cộng thêm giờ thì dùng [withBonus].
class DailyAllowance {
  const DailyAllowance({
    required this.limitMinutes,
    required this.usedMinutes,
    this.bonusMinutes = 0,
    this.apps = const [],
  });

  final int limitMinutes;
  final int usedMinutes;

  /// Phút được phụ huynh duyệt thêm hôm nay (FR-11).
  final int bonusMinutes;
  final List<AppAllowance> apps;

  int get totalMinutes => limitMinutes + bonusMinutes;

  int get remainingMinutes => math.max(0, totalMinutes - usedMinutes);

  /// Tỉ lệ còn lại, 0..1 — dùng cho vòng tiến độ.
  double get remainingFraction =>
      totalMinutes == 0 ? 0 : remainingMinutes / totalMinutes;

  bool get isExhausted => remainingMinutes == 0;

  DailyAllowance withBonus(int minutes) {
    if (minutes <= 0) {
      throw ArgumentError.value(minutes, 'minutes', 'Phải lớn hơn 0');
    }
    return DailyAllowance(
      limitMinutes: limitMinutes,
      usedMinutes: usedMinutes,
      bonusMinutes: bonusMinutes + minutes,
      apps: apps,
    );
  }
}
