import 'package:fl_clash/clash/clash.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/xboard.dart';

class LatencyService {
  final Ref _ref;

  LatencyService(this._ref);

  Future<Map<String, int>> testNodes(List<Proxy> nodes) async {
    final Map<String, int> latencies = {};
    if (nodes.isEmpty) {
      return latencies;
    }

    // 从配置文件获取延迟测试URL（开源友好：可在 xboard.config.json 中配置）
    final testUrl = await ConfigFileLoaderHelper.getLatencyTestUrl();
    final List<Future> tasks = [];
    for (final node in nodes) {
      tasks.add(
        clashCore.getDelay(testUrl, node.name).then((delay) {
          latencies[node.name] = delay.value ?? -1;
        }).catchError((_) {
          latencies[node.name] = -1;
        }),
      );
    }
    await Future.wait(tasks);
    _persist(nodes, latencies, testUrl);
    return latencies;
  }

  /// 测速结果写回全局延迟表：首页、节点选择条、各分组卡片读的都是这张表，
  /// 这样「节点页测速」之后首页的延迟会立刻跟着变。
  ///
  /// 同一个节点可能被不同 testUrl 键索引（分组自带 testUrl 时用它，否则用设置里的），
  /// 所以几个键都写一遍，保证任何读取路径都能命中最新值。
  void _persist(List<Proxy> nodes, Map<String, int> latencies, String usedUrl) {
    String appUrl = usedUrl;
    try {
      appUrl = _ref.read(appSettingProvider).testUrl;
    } catch (_) {
      // provider 未就绪时退回测速实际使用的地址
    }
    final delays = <Delay>[];
    for (final node in nodes) {
      final value = latencies[node.name];
      if (value == null) continue;
      for (final url in <String>{usedUrl, appUrl}) {
        delays.add(Delay(name: node.name, url: url, value: value));
      }
    }
    if (delays.isEmpty) return;
    try {
      globalState.appController.setDelays(delays);
    } catch (_) {
      // 主控制器未就绪时忽略，页面内的本地结果仍会显示
    }
  }
}

final latencyServiceProvider = Provider<LatencyService>((ref) {
  return LatencyService(ref);
});
