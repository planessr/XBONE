/// 工单排障调试缓存：暂存最近一次工单接口的原始响应与错误，
/// 供业务层写入本地文件日志，定位后端真实字段结构（临时排障用）。
class TicketDebug {
  TicketDebug._();

  /// 最近一次工单接口的完整原始响应外壳（未做模型转换）。
  static Map<String, dynamic>? lastRaw;

  /// 最近一次工单接口抛出的错误信息。
  static String? lastError;

  /// 最近一次响应对应的接口路径。
  static String? lastPath;

  static void record(Map<String, dynamic>? raw, String path) {
    lastRaw = raw;
    lastPath = path;
    lastError = null;
  }

  static void recordError(Object error, String path) {
    lastError = error.toString();
    lastPath = path;
  }
}
