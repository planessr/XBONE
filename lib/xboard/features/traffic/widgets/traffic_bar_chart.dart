import 'package:flutter/material.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/features/traffic/providers/traffic_log_provider.dart';

/// 本月每日上传 / 下载用量柱状图（自绘，无第三方图表依赖）。
class TrafficBarChart extends StatelessWidget {
  final List<TrafficLogEntry> entries;

  const TrafficBarChart({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _Legend(color: Colors.blue, label: context.xb('上传', 'Upload')),
            const SizedBox(width: 16),
            _Legend(color: Colors.orange, label: context.xb('下载', 'Download')),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 180,
          child: CustomPaint(
            size: const Size(double.infinity, 180),
            painter: _BarPainter(entries: entries, scheme: scheme),
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;

  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  final List<TrafficLogEntry> entries;
  final ColorScheme scheme;

  _BarPainter({required this.entries, required this.scheme});

  String _shortDate(int unixSeconds) {
    final dt = DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.month)}-${two(dt.day)}';
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (entries.isEmpty) return;

    var maxValue = 1;
    for (final e in entries) {
      if (e.upload > maxValue) maxValue = e.upload;
      if (e.download > maxValue) maxValue = e.download;
    }

    // 水平参考线
    final gridPaint = Paint()
      ..color = scheme.outline.withOpacity(0.12)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final groupWidth = size.width / entries.length;
    final barWidth = groupWidth * 0.28;
    final upPaint = Paint()..color = Colors.blue;
    final downPaint = Paint()..color = Colors.orange;

    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      final upHeight = size.height * (e.upload / maxValue);
      final downHeight = size.height * (e.download / maxValue);

      final groupX = groupWidth * i;
      // 上传柱（左）
      canvas.drawRect(
        Rect.fromLTWH(groupX + groupWidth * 0.16, size.height - upHeight,
            barWidth, upHeight),
        upPaint,
      );
      // 下载柱（右）
      canvas.drawRect(
        Rect.fromLTWH(groupX + groupWidth * 0.52, size.height - downHeight,
            barWidth, downHeight),
        downPaint,
      );

      // 日期标签
      final tp = TextPainter(
        text: TextSpan(
          text: _shortDate(e.recordAt),
          style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas,
          Offset(groupX + (groupWidth - tp.width) / 2, size.height - 4));
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter oldDelegate) =>
      oldDelegate.entries != entries;
}
