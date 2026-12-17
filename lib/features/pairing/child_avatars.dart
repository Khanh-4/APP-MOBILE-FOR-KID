import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/child_profile.dart';

/// Avatar có sẵn cho hồ sơ con (FR-03; người phụ trách: Hợp). Firestore lưu
/// khóa (`children.avatar`, ví dụ "cat"), app đổi ra emoji; không cần tải
/// ảnh lên nên không phải dùng Firebase Storage.
abstract final class ChildAvatars {
  static const all = <String, String>{
    'cat': '🐱',
    'dog': '🐶',
    'rabbit': '🐰',
    'fox': '🦊',
    'panda': '🐼',
    'tiger': '🐯',
    'frog': '🐸',
    'unicorn': '🦄',
  };

  /// Emoji của [key], hoặc `null` nếu khóa không có (avatar cũ, dữ liệu hỏng).
  static String? emojiOf(String? key) => all[key];

  /// Chữ cái đầu của tên gọi (từ cuối trong tên tiếng Việt): "Bé An" → "A".
  static String initialOf(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    final given = words.last;
    return given.isEmpty ? '?' : given.characters.first.toUpperCase();
  }
}

/// Ô avatar vuông bo góc: emoji đã chọn, hoặc chữ cái đầu của tên.
/// Màu xanh khi đã liên kết máy, cam khi chưa.
class ChildAvatar extends StatelessWidget {
  const ChildAvatar({super.key, required this.child, this.size = 52});

  final ChildProfile child;
  final double size;

  @override
  Widget build(BuildContext context) {
    final paired = child.isPaired;
    final emoji = ChildAvatars.emojiOf(child.avatar);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: paired ? AppColors.primarySoft : AppColors.accentSoft,
        borderRadius: BorderRadius.circular(size * 0.35),
      ),
      child: Text(
        emoji ?? ChildAvatars.initialOf(child.name),
        style: TextStyle(
          fontSize: emoji == null ? size * 0.42 : size * 0.55,
          fontWeight: FontWeight.w800,
          color: paired ? AppColors.primary : AppColors.accentDeep,
        ),
      ),
    );
  }
}

/// Hàng chọn avatar trong màn "Thêm con". [selected] `null` = chưa chọn.
class AvatarPicker extends StatelessWidget {
  const AvatarPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final MapEntry(:key, :value) in ChildAvatars.all.entries)
          Semantics(
            button: true,
            selected: key == selected,
            label: 'Avatar $key',
            child: InkWell(
              // Bấm lại avatar đang chọn thì bỏ chọn.
              onTap: () => onChanged(key == selected ? null : key),
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: key == selected
                      ? AppColors.primarySoft
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: key == selected
                        ? AppColors.primary
                        : AppColors.border,
                    width: key == selected ? 2 : 1,
                  ),
                ),
                child: Text(value, style: const TextStyle(fontSize: 28)),
              ),
            ),
          ),
      ],
    );
  }
}
