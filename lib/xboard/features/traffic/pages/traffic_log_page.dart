import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/features/traffic/providers/traffic_log_provider.dart';
import 'package:fl_clash/xboard/features/traffic/widgets/traffic_bar_chart.dart';

/// 流量使用明细页：展示本月每日上传 / 下载记录。
class TrafficLogPage extends ConsumerWidget {
  const TrafficLogPage({super.key});

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    const units = ['KB', 'MB', 'GB', 'TB'];
    double size = bytes.toDouble();
    var unit = -1;
    do {
      size /= 1024;
      unit++;
    } while (size >= 1024 && unit < units.length - 1);
    return '${size.toStringAsFixed(2)} ${units[unit]}';
  }

  String _formatDate(int unixSeconds) {
    final dt = DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncLogs = ref.watch(trafficLogProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('流量明细')),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(trafficLogProvider.future),
        child: asyncLogs.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 80),
              Center(
                child: Column(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 48),
                    const SizedBox(height: 16),
                    Text('获取流量记录失败',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text('$e', style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.refresh(trafficLogProvider.future),
                      child: const Text('重新获取'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          data: (logs) {
            final totalUpload = logs.fold<int>(0, (s, e) => s + e.upload);
            final totalDownload = logs.fold<int>(0, (s, e) => s + e.download);

            if (logs.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 80),
                  Center(
                    child: Column(
                      children: [
                        Icon(Icons.bar_chart, color: Colors.grey, size: 48),
                        SizedBox(height: 16),
                        Text('本月暂无流量使用记录'),
                      ],
                    ),
                  ),
                ],
              );
            }

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('本月用量汇总',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 12),
                        _SummaryRow(
                          label: '总上传',
                          value: _formatBytes(totalUpload),
                          color: Colors.blue,
                        ),
                        const SizedBox(height: 8),
                        _SummaryRow(
                          label: '总下载',
                          value: _formatBytes(totalDownload),
                          color: Colors.orange,
                        ),
                        const SizedBox(height: 8),
                        _SummaryRow(
                          label: '合计流量',
                          value: _formatBytes(totalUpload + totalDownload),
                          color: Colors.green,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('用量趋势',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 12),
                        TrafficBarChart(entries: logs.reversed.toList()),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < logs.length; i++)
                        _LogRow(
                          entry: logs[i],
                          formatBytes: _formatBytes,
                          formatDate: _formatDate,
                          showDivider: i != logs.length - 1,
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryRow({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 14)),
        Text(value,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}

class _LogRow extends StatelessWidget {
  final TrafficLogEntry entry;
  final String Function(int) formatBytes;
  final String Function(int) formatDate;
  final bool showDivider;

  const _LogRow({
    required this.entry,
    required this.formatBytes,
    required this.formatDate,
    required this.showDivider,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.show_chart, color: Colors.blue, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatDate(entry.recordAt),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  '上传 ${formatBytes(entry.upload)} · 下载 ${formatBytes(entry.download)}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatBytes(entry.total),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              if (entry.serverRate != null)
                Text('倍率 ×${entry.serverRate}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ],
      ),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0x11000000), width: 1)),
            )
          : null,
    );
  }
}
