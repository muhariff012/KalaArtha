import 'package:flutter/material.dart';
import 'package:kalaartha/design_tokens.dart';
import 'package:kalaartha/services/sync_service.dart';
import 'package:kalaartha/state.dart';

/// Indikator server real-time KalaArtha.
///
/// Warna tidak berdiri sendiri: selalu ada titik, ikon, dan label
/// teks. Ketuk indikator untuk membuka Pengaturan integrasi.
class RealtimeStatusIndicator extends StatelessWidget {
  const RealtimeStatusIndicator({
    super.key,
    required this.store,
    this.compact = false,
    this.iconOnly = false,
    this.onTap,
  });

  final AppStore store;
  final bool compact;
  final bool iconOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final RealtimeConnectionState state = store.realtimeConnectionState;
    final Color color = switch (state) {
      RealtimeConnectionState.connected => AppColors.success,
      RealtimeConnectionState.checking ||
      RealtimeConnectionState.syncing =>
        theme.colorScheme.primary,
      RealtimeConnectionState.pending ||
      RealtimeConnectionState.notChecked ||
      RealtimeConnectionState.notConfigured =>
        AppColors.warning,
      RealtimeConnectionState.disconnected ||
      RealtimeConnectionState.conflict =>
        theme.colorScheme.error,
      RealtimeConnectionState.local => theme.colorScheme.outline,
    };
    final IconData icon = switch (state) {
      RealtimeConnectionState.local => Icons.computer_outlined,
      RealtimeConnectionState.notConfigured => Icons.cloud_off_outlined,
      RealtimeConnectionState.notChecked => Icons.cloud_queue_outlined,
      RealtimeConnectionState.checking => Icons.cloud_sync_outlined,
      RealtimeConnectionState.connected => Icons.cloud_done_outlined,
      RealtimeConnectionState.syncing => Icons.sync,
      RealtimeConnectionState.pending => Icons.schedule_outlined,
      RealtimeConnectionState.disconnected => Icons.cloud_off_outlined,
      RealtimeConnectionState.conflict => Icons.warning_amber_outlined,
    };
    final bool busy = state == RealtimeConnectionState.checking ||
        state == RealtimeConnectionState.syncing;
    final String label = compact
        ? state.shortLabelFor(store.isEnglish)
        : state.labelFor(store.isEnglish);
    final String tooltip =
        '${state.labelFor(store.isEnglish)}. ${store.realtimeConnectionDetail}';

    final Widget pill = Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          if (busy)
            SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: color,
              ),
            )
          else
            Icon(icon, size: 16, color: color),
          if (!iconOnly) ...<Widget>[
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return Semantics(
      button: onTap != null,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: onTap == null
            ? pill
            : Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(999),
                  child: pill,
                ),
              ),
      ),
    );
  }
}
