import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart';
import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';
import 'package:fl_clash/xboard/core/core.dart';

part 'generated/ticket_state.g.dart';

final _logger = FileLogger('ticket_state.dart');

/// 工单状态管理

/// 获取工单列表
@riverpod
Future<List<TicketModel>> getTickets(Ref ref) async {
  final sdk = await ref.watch(xboardSdkProvider.future);
  final list = await sdk.ticket.getTickets();
  _logger.info('[工单列表] 拉取到 ${list.length} 条；路径=${TicketDebug.lastPath ?? '-'} '
      '错误=${TicketDebug.lastError ?? '无'}');
  return list;
}

/// 获取单个工单
@riverpod
Future<TicketDetailModel> getTicket(Ref ref, int id) async {
  final sdk = await ref.watch(xboardSdkProvider.future);
  final detail = await sdk.ticket.getTicket(id);
  _dumpTicketRaw(id, detail.messages.length);
  return detail;
}

/// 把最近一次工单详情的后端原始响应写入文件日志，便于定位真实字段结构。
void _dumpTicketRaw(int id, int messageCount) {
  final raw = TicketDebug.lastRaw;
  final path = TicketDebug.lastPath ?? '-';
  final err = TicketDebug.lastError;
  _logger.info('[工单详情] id=$id 路径=$path 解析消息数=$messageCount 错误=${err ?? '无'}');

  if (raw == null) {
    _logger.warning('[工单详情] 无原始响应缓存');
    return;
  }

  try {
    final data = raw['data'];
    _logger.info('[工单详情] 顶层键=${raw.keys.toList()} status=${raw['status']} '
        'success=${raw['success']} message=${raw['message']} data类型=${data.runtimeType}');

    if (data is Map) {
      _logger.info('[工单详情] data键=${data.keys.toList()}');
      const candidates = [
        'messages',
        'message',
        'replies',
        'reply',
        'chat',
        'contents'
      ];
      for (final k in candidates) {
        final v = data[k];
        if (v != null) {
          final desc = v is List ? '列表长度=${v.length}' : '类型=${v.runtimeType}';
          _logger.info('[工单详情] 候选键 $k: $desc');
        }
      }
    }

    final text = jsonEncode(raw);
    _logger.info(
        '[工单详情] 原始响应: ${text.length > 800 ? '${text.substring(0, 800)}…' : text}');
  } catch (e) {
    _logger.error('[工单详情] 诊断解析失败', e);
  }
}
