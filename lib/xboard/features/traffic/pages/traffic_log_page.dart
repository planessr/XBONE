import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/traffic/providers/traffic_log_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 用量页（复刻 Data usage）：总量、本月上下行/计费、每日趋势图
class TrafficLogPage extends ConsumerWidget {
  const TrafficLogPage({super.key});

  String _fmt(num bytes, {int digits = 2}) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB', 'PB'];
    var v = bytes.toDouble();
    var i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v.toStringAsFixed(v >= 100 ? 1 : digits)} ${units[i]}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    final asyncLogs = ref.watch(trafficLogProvider);
    final userInfo = ref.watch(userInfoProvider);
    final subInfo = ref.watch(subscriptionInfoProvider);

    final logs = asyncLogs.valueOrNull ?? const <TrafficLogEntry>[];
    final sumUp = logs.fold<int>(0, (a, b) => a + b.upload);
    final sumDown = logs.fold<int>(0, (a, b) => a + b.download);
    final sumTotal = sumUp + sumDown;

    // 本期已用必须取自订阅头（服务端当前周期统计，重置/续费后会归零），
    // 日志是历史累计、含重置前的数据，只能用来画趋势，不能拿来算剩余。
    final profileSub = ref.watch(currentProfileProvider)?.subscriptionInfo;
    final hasHeader = (profileSub?.total ?? 0) > 0;
    final headerUsed = (profileSub?.upload ?? 0) + (profileSub?.download ?? 0);
    final userUsed =
        (userInfo?.uploadedBytes ?? 0) + (userInfo?.downloadedBytes ?? 0);

    final up = hasHeader ? (profileSub?.upload ?? 0) : sumUp;
    final down = hasHeader ? (profileSub?.download ?? 0) : sumDown;
    final used = hasHeader
        ? (headerUsed > userUsed ? headerUsed : userUsed)
        : (userUsed > 0 ? userUsed : sumTotal);
    final total = hasHeader
        ? profileSub!.total
        : (userInfo?.transferLimit ?? subInfo?.transferLimit ?? 0);
    final left = total > used ? total - used : 0;
    final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.02;

    var rate = 1.0;
    for (final e in logs) {
      if (e.serverRate != null && e.serverRate! > 0) {
        rate = e.serverRate!;
        break;
      }
    }
    // 计费同样按本期口径，避免出现「已用 0 / 计费 85 GB」这种自相矛盾的展示
    final charged = used;

    // 按天聚合
    final upMap = <String, int>{};
    final downMap = <String, int>{};
    for (final e in logs) {
      final d = DateTime.fromMillisecondsSinceEpoch(e.recordAt * 1000);
      final key =
          '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      upMap[key] = (upMap[key] ?? 0) + e.upload;
      downMap[key] = (downMap[key] ?? 0) + e.download;
    }
    final keys = upMap.keys.toList()..sort();
    final recent = keys.length > 7 ? keys.sublist(keys.length - 7) : keys;
    final bars = [
      for (final k in recent)
        XbBarDatum(
          label: k,
          up: upMap[k] ?? 0,
          down: downMap[k] ?? 0,
          tip:
              '$k · ${_fmt(upMap[k] ?? 0)} ↑ / ${_fmt(downMap[k] ?? 0)} ↓ · ${_fmt((upMap[k] ?? 0) + (downMap[k] ?? 0))}',
        ),
    ];
    final peak = bars.isEmpty
        ? 0
        : bars.map((e) => e.total).reduce((a, b) => a > b ? a : b);

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('用量', 'Data usage')),
          Expanded(
            child: RefreshIndicator(
              color: XbColors.brandSoft,
              backgroundColor: XbColors.card,
              onRefresh: () async => ref.refresh(trafficLogProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: [
                  XbCard(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              _fmt(used),
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: XbColors.text,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '/ ${_fmt(total)}',
                              style: TextStyle(
                                  fontSize: 12.5, color: XbColors.textSub),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 7,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.10),
                            valueColor:
                                AlwaysStoppedAnimation(XbColors.brandSoft),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _pill('↑ ${_fmt(up)}', const Color(0xFF7C5CFF)),
                            _pill('↓ ${_fmt(down)}', XbColors.blue),
                            _pill(
                              context.xb(
                                  '剩余 ${_fmt(left)}', 'Left ${_fmt(left)}'),
                              XbColors.ok,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  XbSectionTitle(context.xb('本周期', 'This cycle')),
                  XbCard(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _statDot(context.xb('上传', 'Upload'),
                                const Color(0xFF7C5CFF), _fmt(up)),
                            _statDot(context.xb('下载', 'Download'),
                                XbColors.blue, _fmt(down)),
                            _statDot(context.xb('计费', 'Charged'), XbColors.warn,
                                _fmt(charged)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: XbColors.outline,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline_rounded,
                                  size: 14, color: XbColors.brandSoft),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  context.xb(
                                    '（上传 + 下载）× 节点倍率 = 计费流量',
                                    '(Upload + Download) × node rate = charged',
                                  ),
                                  style: TextStyle(
                                      fontSize: 11, color: XbColors.textSub),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  XbSectionTitle(context.xb('趋势', 'Trend')),
                  XbCard(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _legend(context.xb('上行', 'Up'),
                                const Color(0xFF7C5CFF)),
                            const SizedBox(width: 12),
                            _legend(context.xb('下行', 'Down'), XbColors.blue),
                            const Spacer(),
                            Text(
                              '${context.xb('峰值', 'Peak')} ${_fmt(peak)}',
                              style: TextStyle(
                                  fontSize: 10.5, color: XbColors.textSub),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        XbBarChart(data: bars),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        '${context.xb('计费倍率', 'Rate')} × ${rate.toStringAsFixed(rate == rate.roundToDouble() ? 0 : 1)}',
                        style: XbText.tiny,
                      ),
                      const Spacer(),
                      Text('${context.xb('计费', 'Charged')} ${_fmt(charged)}',
                          style: XbText.tiny),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
            fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  Widget _statDot(String label, Color color, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(label, style: XbText.tiny),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: XbColors.text),
          ),
        ],
      ),
    );
  }

  Widget _legend(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 10.5, color: XbColors.textSub)),
      ],
    );
  }
}
