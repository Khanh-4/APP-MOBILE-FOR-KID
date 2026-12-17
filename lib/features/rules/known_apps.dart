/// Các app trẻ hay dùng, để phụ huynh chọn nhanh khi đặt giới hạn hoặc chặn
/// app (FR-07). App khác thì nhập tên gói (ví dụ `com.example.game`).
///
/// Khi máy con đồng bộ danh sách app đã cài (`getInstalledApps`) thì nên lấy
/// danh sách thật thay cho bảng này.
abstract final class KnownApps {
  static const all = <({String packageName, String name})>[
    (packageName: 'com.google.android.youtube', name: 'YouTube'),
    (packageName: 'com.google.android.apps.youtube.kids', name: 'YouTube Kids'),
    (packageName: 'com.zhiliaoapp.musically', name: 'TikTok'),
    (packageName: 'com.facebook.katana', name: 'Facebook'),
    (packageName: 'com.facebook.orca', name: 'Messenger'),
    (packageName: 'com.instagram.android', name: 'Instagram'),
    (packageName: 'com.zing.zalo', name: 'Zalo'),
    (packageName: 'com.roblox.client', name: 'Roblox'),
    (packageName: 'com.mojang.minecraftpe', name: 'Minecraft'),
    (packageName: 'com.garena.game.kgvn', name: 'Liên Quân Mobile'),
    (packageName: 'com.dts.freefireth', name: 'Free Fire'),
    (packageName: 'com.supercell.clashofclans', name: 'Clash of Clans'),
    (packageName: 'com.android.chrome', name: 'Chrome'),
    (packageName: 'com.netflix.mediaclient', name: 'Netflix'),
  ];

  static final _packagePattern = RegExp(
    r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$',
  );

  /// Tên gói Android hợp lệ: ít nhất hai đoạn, mỗi đoạn bắt đầu bằng chữ.
  static bool isValidPackage(String value) =>
      _packagePattern.hasMatch(value.trim());

  static String? nameOf(String packageName) {
    for (final app in all) {
      if (app.packageName == packageName) return app.name;
    }
    return null;
  }
}
