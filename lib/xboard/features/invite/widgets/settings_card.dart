import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/xboard/core/core.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/theme_dialog.dart';

/// 个人中心 / 设置卡片：主题切换、运行日志导出。
class SettingsCard extends ConsumerWidget {
  const SettingsCard({super.key});

  /// 导出运行日志到应用数据目录，并把日志尾部复制到剪贴板，便于反馈问题。
  Future<void> _exportLog(BuildContext context) async {
    try {
      final dir = await appPath.homeDirPath;
      final file = await FileLoggerImpl.instance?.exportTo(dir);
      final tail = await FileLoggerImpl.instance?.readTail(500);
      if (tail != null && tail.trim().isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: tail));
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            file != null
                ? '日志已导出，内容已复制到剪贴板\n$file'
                : '暂无可导出的日志',
          ),
          backgroundColor: file != null ? Colors.green : Colors.orange,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('导出失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.settings, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  '设置',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              dense: true,
              leading: const Icon(Icons.brightness_6),
              title: const Text('切换主题'),
              contentPadding: EdgeInsets.zero,
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => const ThemeDialog(),
                );
              },
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('导出运行日志'),
              subtitle: const Text('把订阅、解密等排障日志导出并复制'),
              contentPadding: EdgeInsets.zero,
              onTap: () => _exportLog(context),
            ),
          ],
        ),
      ),
    );
  }
}
