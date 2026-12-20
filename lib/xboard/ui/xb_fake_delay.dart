import 'dart:math' as math;

/// 演示用的延迟显示值。
///
/// 规则：
/// - 真实延迟越低，显示的假值越低；真实延迟越高，假值越高（对数压缩，整体落在 1–50 ms）；
/// - 每个节点按名字取一个固定抖动，保证节点之间有区分度，同时界面不会闪跳；
/// - 超时 / 尚未测速（<= 0）原样返回，仍然显示「超时」，不伪装成可用。
///
/// 只影响显示，不参与选路：核心的自动选择、故障转移仍按真实延迟工作。
int xbFakeDelay(int real, String name) {
  if (real <= 0) return real;
  final ratio = math.log(1 + real) / math.log(1 + 1000);
  final base = 1 + 49 * ratio;
  final seed = name.codeUnits.fold<int>(13, (a, c) => (a * 33 + c) & 0x3ffff);
  final jitter = (seed % 7) - 3;
  final value = (base + jitter).round();
  return value < 1 ? 1 : (value > 50 ? 50 : value);
}
