import 'dart:ui' show FontFeature;

import 'package:fl_clash/xboard/core/build_info.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

import '../models/update_entry.dart';
import '../providers/update_controller.dart';

/// 版本与更新：当前使用 / 最新版本 / 更新历史（版本号即提交短哈希）
class XbUpdatePage extends ConsumerStatefulWidget {
  const XbUpdatePage({super.key});

  @override
  ConsumerState<XbUpdatePage> createState() => _XbUpdatePageState();
}

class _XbUpdatePageState extends ConsumerState<XbUpdatePage> {
  static const gold = Color(0xFFF2C14E);

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(updateControllerProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider);
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final current = state.manifest?.currentVersion ??
        (state.entries.isNotEmpty ? state.entries.first.version : XbBuild.hash);
    final currentEntry = state.entries.isNotEmpty
        ? state.entries.firstWhere(
            (e) => e.version == current,
            orElse: () => state.entries.first,
          )
        : null;
    final latest = state.latest;
    // 拉取失败时不要装作“已是最新”，直接把错误顶上来
    final hasUpdate =
        state.error == null && (state.manifest?.hasUpdate ?? false);
    final latestSize =
        latest?.sizeText.isNotEmpty == true ? latest!.sizeText : '';

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(
            title: context.xb('版本与更新', 'Version & Updates'),
            trailing: SizedBox(
              width: 40,
              height: 40,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: state.loading ? null : () => controller.load(),
                child: AnimatedRotation(
                  turns: state.loading ? 1 : 0,
                  duration: const Duration(milliseconds: 900),
                  child: Icon(
                    Icons.refresh_rounded,
                    size: 21,
                    color: state.loading ? XbColors.textDim : XbColors.text,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: XbColors.brandSoft,
              backgroundColor: XbColors.card,
              onRefresh: controller.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  _CurrentCard(
                    version: current,
                    entry: currentEntry,
                  ),
                  const SizedBox(height: 8),
                  _ManifestLine(state: state),
                  const SizedBox(height: 12),
                  if (state.error == null)
                    _LatestCard(
                      state: state,
                      hasUpdate: hasUpdate,
                      latest: latest,
                      sizeText: latestSize,
                      accent: gold,
                      onDownload: () {
                        final s = ref.read(updateControllerProvider);
                        if (s.downloadedPath != null) {
                          controller.install();
                        } else {
                          controller.download();
                        }
                      },
                      onCancel: controller.cancel,
                    ),
                  if (state.error != null) ...[
                    const SizedBox(height: 12),
                    _ErrorBox(
                      message: state.error!,
                      onRetry: () => controller.load(),
                    ),
                  ],
                  const SizedBox(height: 22),
                  _HistoryHeader(count: state.entries.length),
                  const SizedBox(height: 10),
                  if (state.loading && !state.checked)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: XbColors.brandSoft,
                        ),
                      ),
                    )
                  else
                    for (var i = 0; i < state.entries.length; i++)
                      _HistoryTile(
                        entry: state.entries[i],
                        isCurrent: state.entries[i].version == current,
                        isFirst: i == 0,
                        isLast: i == state.entries.length - 1,
                        accent: gold,
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一行自检信息：清单是不是真的从服务器拉的、什么时候拉的
class _ManifestLine extends StatelessWidget {
  final UpdatePageState state;
  const _ManifestLine({required this.state});

  @override
  Widget build(BuildContext context) {
    final at = state.manifest?.fetchedAt;
    final String text;
    if (state.error != null) {
      text = context.xb('清单：拉取失败', 'Manifest: failed');
    } else if (at == null) {
      text = context.xb('清单：本地缓存', 'Manifest: cache');
    } else {
      final t = _fmtDate(at);
      text = context.xb(
        '清单：服务器直连 · $t · ${state.entries.length} 条',
        'Manifest: live · $t · ${state.entries.length}',
      );
    }
    final color = state.error != null ? XbColors.danger : XbColors.textDim;
    return Row(
      children: [
        Icon(
          state.error != null
              ? Icons.error_outline_rounded
              : Icons.cloud_done_rounded,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: color),
          ),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  final double size;
  const _Dot({required this.color, this.size = 7});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 6),
        ],
      ),
    );
  }
}

String _fmtDate(DateTime? d) {
  if (d == null) return '';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

class _CurrentCard extends StatelessWidget {
  final String version;
  final UpdateEntry? entry;

  const _CurrentCard({required this.version, this.entry});

  @override
  Widget build(BuildContext context) {
    final date = _fmtDate(entry?.publishedAt);
    final size = entry?.sizeText ?? '';
    final meta = [date, size].where((e) => e.isNotEmpty).join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: XbColors.cardFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: XbColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _Dot(color: _XbUpdatePageState.gold),
              const SizedBox(width: 7),
              Text(
                context.xb('当前使用', 'In use'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: XbColors.textSub,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            version,
            style: TextStyle(
              fontSize: 30,
              height: 1.1,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: XbColors.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              meta,
              style: TextStyle(fontSize: 12, color: XbColors.textSub),
            ),
          ],
        ],
      ),
    );
  }
}

class _LatestCard extends StatelessWidget {
  final UpdatePageState state;
  final bool hasUpdate;
  final UpdateEntry? latest;
  final String sizeText;
  final Color accent;
  final VoidCallback onDownload;
  final VoidCallback onCancel;

  const _LatestCard({
    required this.state,
    required this.hasUpdate,
    required this.latest,
    required this.sizeText,
    required this.accent,
    required this.onDownload,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final busy = state.downloading || state.installing;
    final isLatest = !hasUpdate;
    final currentVersion = state.manifest?.currentVersion ?? XbBuild.hash;
    final stale = isLatest &&
        latest != null &&
        latest!.version != currentVersion;
    final title = !isLatest
        ? context.xb('发现新版本', 'New version available')
        : stale
            ? context.xb('服务器最新 ${latest!.version}', 'Server latest ${latest!.version}')
            : context.xb('已是最新版本', 'Up to date');
    final version = latest?.version ?? '';
    final notes = (latest?.notes ?? '').trim();
    final failed = state.downloadError != null;
    final downloaded = state.downloadedPath != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: XbColors.cardFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: XbColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Dot(color: isLatest ? XbColors.textDim : accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isLatest ? XbColors.textSub : accent,
                  ),
                ),
              ),
              if (sizeText.isNotEmpty)
                Text(
                  sizeText,
                  style: TextStyle(fontSize: 12, color: XbColors.textDim),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            version.isEmpty ? '—' : version,
            style: TextStyle(
              fontSize: 28,
              height: 1.1,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: XbColors.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (latest?.publishedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              _fmtDate(latest!.publishedAt),
              style: TextStyle(fontSize: 12, color: XbColors.textSub),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final line in notes
                .split('\n')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 7),
                      child: Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: XbColors.textDim,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        line.replaceFirst(RegExp(r'^[-*•]\s*'), ''),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: XbColors.textSub,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          if (state.downloading)
            _ProgressButton(
              progress: state.progress,
              onCancel: onCancel,
              label: context.xb('取消', 'Cancel'),
            )
          else
            SizedBox(
              height: 46,
              width: double.infinity,
              child: isLatest
                  ? Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: XbColors.fieldFill,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: XbColors.outline),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_rounded,
                              size: 18, color: XbColors.textSub),
                          const SizedBox(width: 6),
                          Text(
                            stale
                                ? context.xb('该版本早于当前安装，无需升级', 'Older than installed')
                                : context.xb('已是最新版本', 'Up to date'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: XbColors.textSub,
                            ),
                          ),
                        ],
                      ),
                    )
                  : GestureDetector(
                      onTap: busy ? null : onDownload,
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: XbColors.brandGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (state.installing)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            else
                              const Icon(Icons.system_update_rounded,
                                  size: 18, color: Colors.white),
                            const SizedBox(width: 7),
                            Text(
                              downloaded
                                  ? context.xb('立即安装', 'Install now')
                                  : context.xb('立即更新', 'Update now'),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          if (failed) ...[
            const SizedBox(height: 8),
            Text(
              state.downloadError == 'permission'
                  ? context.xb(
                      '请允许「安装未知应用」后重试',
                      'Allow installing unknown apps, then retry',
                    )
                  : context.xb(
                      '下载失败，点按钮重试',
                      'Download failed, tap to retry',
                    ),
              style: const TextStyle(fontSize: 11.5, color: XbColors.danger),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressButton extends StatelessWidget {
  final double progress;
  final VoidCallback onCancel;
  final String label;

  const _ProgressButton({
    required this.progress,
    required this.onCancel,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: GestureDetector(
        onTap: onCancel,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: XbColors.fieldFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: XbColors.outline),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress.clamp(0.02, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: XbColors.brandSoft.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
              Center(
                child: Text(
                  '${(progress * 100).toStringAsFixed(0)}% · $label',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: XbColors.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  final int count;
  const _HistoryHeader({required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 15,
          decoration: BoxDecoration(
            color: _XbUpdatePageState.gold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          context.xb('更新历史', 'History'),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: XbColors.text,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          context.xb('$count 个版本', '$count builds'),
          style: TextStyle(fontSize: 11.5, color: XbColors.textDim),
        ),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final UpdateEntry entry;
  final bool isCurrent;
  final bool isFirst;
  final bool isLast;
  final Color accent;

  const _HistoryTile({
    required this.entry,
    required this.isCurrent,
    required this.isFirst,
    required this.isLast,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final dotColor = isCurrent ? accent : const Color(0xFF475069);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              entry.version,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: isCurrent ? XbColors.text : XbColors.textSub,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _fmtDate(entry.publishedAt),
                style: TextStyle(fontSize: 11.5, color: XbColors.textDim),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isCurrent
                    ? accent.withValues(alpha: 0.16)
                    : XbColors.fieldFill,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                isCurrent
                    ? context.xb('当前', 'Current')
                    : context.xb('历史', 'History'),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: isCurrent ? accent : XbColors.textDim,
                ),
              ),
            ),
          ],
        ),
        if (entry.hasNotes) ...[
          const SizedBox(height: 8),
          Text(
            entry.notes
                .split('\n')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .take(4)
                .join('\n'),
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: XbColors.textSub,
            ),
          ),
        ],
        if (entry.sha256Short != null) ...[
          const SizedBox(height: 8),
          Text(
            'sha256 ${entry.sha256Short}',
            style: TextStyle(
              fontSize: 11,
              color: XbColors.textDim,
              letterSpacing: 0.3,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        if (isCurrent) const SizedBox(height: 2),
      ],
    );

    final body = isCurrent
        ? Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.045),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.55)),
            ),
            child: content,
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 2, 2),
            child: content,
          );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                SizedBox(
                  height: 8,
                  child: isFirst
                      ? const SizedBox.shrink()
                      : Container(
                          width: 1.5,
                          color: dotColor.withValues(alpha: 0.35),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: _Dot(color: dotColor, size: isCurrent ? 9 : 7),
                ),
                Expanded(
                  child: isLast
                      ? const SizedBox.shrink()
                      : Container(
                          width: 1.5,
                          color: dotColor.withValues(alpha: 0.35),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18, top: 2),
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBox({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: XbColors.cardFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: XbColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.xb('拉取更新信息失败', 'Failed to load update info'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: XbColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: XbColors.textDim),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: onRetry,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: XbColors.fieldFill,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: XbColors.outline),
              ),
              child: Text(
                context.xb('重试', 'Retry'),
                style: TextStyle(fontSize: 12.5, color: XbColors.text),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
