import 'package:flutter/material.dart';

/// Visible whenever a displayed snapshot was not freshly retrieved.
class DirectoryCacheNotice extends StatelessWidget {
  final DateTime? checkedAt;
  final VoidCallback? onRetry;
  final bool compact;

  const DirectoryCacheNotice({
    super.key,
    required this.checkedAt,
    this.onRetry,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final localTime = checkedAt?.toLocal();
    final format = MaterialLocalizations.of(context);
    final checked = localTime == null
        ? 'Last checked date unavailable'
        : 'Last checked: ${format.formatShortDate(localTime)} '
              '${format.formatTimeOfDay(TimeOfDay.fromDateTime(localTime))}';
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        key: const ValueKey('directory-cache-notice'),
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 6 : 10,
        ),
        decoration: BoxDecoration(
          color: colors.tertiaryContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_outlined, color: colors.onTertiaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saved information',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colors.onTertiaryContainer,
                    ),
                  ),
                  Text(
                    checked,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onTertiaryContainer,
                    ),
                  ),
                  Text(
                    compact
                        ? 'Status may have changed.'
                        : 'This data is not live. Accreditation may have changed.',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onTertiaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            if (onRetry != null)
              IconButton(
                tooltip: 'Refresh directory',
                onPressed: onRetry,
                icon: Icon(Icons.refresh, color: colors.onTertiaryContainer),
              ),
          ],
        ),
      ),
    );
  }
}
