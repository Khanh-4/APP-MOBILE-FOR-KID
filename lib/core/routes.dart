/// Tên route dùng chung. Điều hướng hiện dùng `Navigator` + named routes;
/// có chuyển sang `go_router` hay không vẫn [CẦN CHỐT] (docs/03-tech-stack.md).
abstract final class AppRoutes {
  static const roleSelection = '/';
  static const parentHome = '/parent';
  static const childHome = '/child';

  /// Phía phụ huynh (Hợp). [pairChild] và [childRules] nhận `ChildProfile`
  /// qua `arguments`.
  static const addChild = '/parent/add-child';
  static const pairChild = '/parent/pair-child';
  static const childRules = '/parent/child-rules';

  /// Màn spike đọc UsageStats thật (tuần 1, chỉ mở từ bản debug).
  static const usageSpike = '/child/usage-spike';
}
