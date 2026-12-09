import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_clash/common/common.dart';
import '../models/update_check_state.dart';
import '../models/update_entry.dart';

class UpdateDialog extends ConsumerWidget {
  final UpdateCheckState state;
  const UpdateDialog({super.key, required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latestEntry = UpdateEntry(
      sha: state.latestVersion ?? '',
      message: state.releaseNotes ?? '',
      isLatest: true,
    );

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: Row(
        children: [
          Icon(
            state.forceUpdate ? Icons.warning : Icons.system_update,
            color: state.forceUpdate
                ? Colors.red
                : Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              state.forceUpdate
                  ? appLocalizations.updateCheckForceUpdate(state.latestVersion ?? '')
                  : appLocalizations.updateCheckNewVersionFound(state.latestVersion ?? ''),
              style: TextStyle(
                color: state.forceUpdate ? Colors.red : null,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    appLocalizations.updateCheckCurrentVersion(state.currentVersion ?? ''),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '本次更新',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 8),
          _buildEntryCard(context, latestEntry, isLatest: true),
          if (state.history.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '历史更新 ${state.history.length}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: state.history
                      .map((entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _buildEntryCard(context, entry, isLatest: false),
                          ))
                      .toList(),
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (!state.forceUpdate)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(appLocalizations.updateCheckUpdateLater),
          ),
        ElevatedButton.icon(
          onPressed: () {
            if (state.updateUrl != null) {
              _launchUrl(state.updateUrl!);
            }
            if (!state.forceUpdate) {
              Navigator.of(context).pop();
            }
          },
          icon: const Icon(Icons.download, size: 18),
          label: Text(state.forceUpdate
              ? appLocalizations.updateCheckMustUpdate
              : appLocalizations.updateCheckUpdateNow),
          style: state.forceUpdate
              ? ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                )
              : null,
        ),
      ],
    );
  }

  Widget _buildEntryCard(
    BuildContext context,
    UpdateEntry entry, {
    required bool isLatest,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final accent = isLatest ? scheme.primary : scheme.onSurface.withValues(alpha: 0.7);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: (isLatest ? scheme.primary : scheme.outline).withValues(alpha: 0.35),
        ),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '构建 ${entry.shortSha}',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (isLatest ? scheme.primary : scheme.outline).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isLatest ? '最新版本' : '历史版本',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (entry.message.isNotEmpty)
            Text(
              '· ${entry.message}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
            ),
        ],
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
