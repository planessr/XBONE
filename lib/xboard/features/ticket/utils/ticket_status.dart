import 'package:flutter/material.dart';

/// 工单状态 / 优先级展示辅助
class TicketStatus {
  const TicketStatus._();

  /// status: 0=处理中, 1=已关闭
  static String statusText(int status) => status == 1 ? '已关闭' : '处理中';

  static Color statusColor(int status, ColorScheme scheme) =>
      status == 1 ? scheme.onSurfaceVariant : scheme.primary;

  /// replyStatus: 0=已回复, 1=等待回复
  static String replyText(int replyStatus) =>
      replyStatus == 1 ? '等待回复' : '已回复';

  static Color replyColor(int replyStatus, ColorScheme scheme) =>
      replyStatus == 1 ? Colors.orange : Colors.green;

  /// level: 0=低, 1=中, 2=高
  static String levelText(int level) {
    switch (level) {
      case 2:
        return '高';
      case 1:
        return '中';
      default:
        return '低';
    }
  }

  static Color levelColor(int level, ColorScheme scheme) {
    switch (level) {
      case 2:
        return Colors.red;
      case 1:
        return Colors.orange;
      default:
        return scheme.onSurfaceVariant;
    }
  }
}
