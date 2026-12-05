import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';

/// 单条流量使用记录（来自 `/api/v1/user/stat/getTrafficLog`）。
class TrafficLogEntry {
  /// 上传字节
  final int upload;

  /// 下载字节
  final int download;

  /// 记录时间（Unix 秒）
  final int recordAt;

  /// 倍率
  final double? serverRate;

  TrafficLogEntry({
    required this.upload,
    required this.download,
    required this.recordAt,
    this.serverRate,
  });

  factory TrafficLogEntry.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    return TrafficLogEntry(
      upload: toNum(json['u']).toInt(),
      download: toNum(json['d']).toInt(),
      recordAt: toNum(json['record_at']).toInt(),
      serverRate: json['server_rate'] is num
          ? (json['server_rate'] as num).toDouble()
          : double.tryParse('${json['server_rate'] ?? ''}'),
    );
  }

  /// 合计流量
  int get total => upload + download;
}

/// 拉取当前账号本月流量使用记录。
final trafficLogProvider =
    FutureProvider.autoDispose<List<TrafficLogEntry>>((ref) async {
  final sdk = await ref.watch(xboardSdkProvider.future);
  final result = await sdk.httpService
      .getRequest('/api/v1/user/stat/getTrafficLog');

  final dynamic data = result['data'];
  final list = data is List ? data : const [];
  return list
      .map((e) => TrafficLogEntry.fromJson(e as Map<String, dynamic>))
      .toList();
});
