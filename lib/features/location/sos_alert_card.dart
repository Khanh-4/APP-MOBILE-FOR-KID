import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import 'child_location_provider.dart';

class SosAlertCard extends StatelessWidget {
  const SosAlertCard({
    super.key,
    required this.childName,
    required this.alert,
    this.onViewLocation,
  });

  final String childName;
  final SosAlert alert;
  final VoidCallback? onViewLocation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final time = alert.sentAt.toLocal();
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    final position = alert.position;
    return AppCard(
      color: AppColors.dangerSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.dangerDeep,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'SOS ưu tiên cao',
                    style: theme.titleMedium?.copyWith(
                      color: AppColors.dangerDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text('$childName đã gửi SOS', style: theme.titleLarge),
          Text(
            '$hour:$minute · ${time.day}/${time.month}',
            style: theme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            position == null
                ? 'Chưa có vị trí kèm theo'
                : 'Vị trí khi gửi: ${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}',
          ),
          if (onViewLocation case final view?)
            TextButton.icon(
              onPressed: view,
              icon: const Icon(Icons.location_on_outlined),
              label: const Text('Xem vị trí SOS'),
            ),
        ],
      ),
    );
  }
}
