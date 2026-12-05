import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart';
import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';

/// 工单列表页面状态
class TicketState {
  final List<TicketModel> tickets;
  final bool isLoading;
  final String? error;

  const TicketState({
    this.tickets = const [],
    this.isLoading = false,
    this.error,
  });

  TicketState copyWith({
    List<TicketModel>? tickets,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return TicketState(
      tickets: tickets ?? this.tickets,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// 工单状态管理（列表 + 新建 / 回复 / 关闭）
class TicketNotifier extends StateNotifier<TicketState> {
  TicketNotifier(this._ref) : super(const TicketState());

  final Ref _ref;

  Future<XBoardSDK> get _sdk async =>
      await _ref.read(xboardSdkProvider.future);

  /// 拉取工单列表
  Future<void> fetch() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final sdk = await _sdk;
      final list = await sdk.ticket.getTickets();
      state = state.copyWith(tickets: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// 新建工单，成功后刷新列表
  Future<void> create({
    required String subject,
    required String message,
    required int level,
  }) async {
    final sdk = await _sdk;
    await sdk.ticket.createTicket(subject, message, level);
    await fetch();
  }

  /// 回复工单（详情页刷新由页面侧 invalidate 完成）
  Future<void> reply(int ticketId, String message) async {
    final sdk = await _sdk;
    await sdk.ticket.replyTicket(ticketId, message);
  }

  /// 关闭工单，成功后刷新列表
  Future<void> close(int ticketId) async {
    final sdk = await _sdk;
    await sdk.ticket.closeTicket(ticketId);
    await fetch();
  }
}

/// 工单列表 Provider
final ticketProvider =
    StateNotifierProvider<TicketNotifier, TicketState>((ref) {
  return TicketNotifier(ref);
});
