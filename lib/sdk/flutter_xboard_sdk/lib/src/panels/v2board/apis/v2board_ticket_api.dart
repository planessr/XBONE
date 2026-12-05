import '../../../core/http/http_service.dart';
import '../../../core/exceptions/xboard_exceptions.dart';
import '../../../core/models/api_response.dart';
import '../../../core/debug/ticket_debug.dart';
import '../../xboard/models/xboard_ticket_models.dart';

/// V2Board 工单 API 实现
class V2BoardTicketApi {
  final HttpService _httpService;

  V2BoardTicketApi(this._httpService);

  /// 校验业务状态：HTTP 200 但 status=fail / success=false 时抛出后端提示
  void _ensureSuccess(ApiResponse<dynamic> response, String operation) {
    if (!response.success) {
      throw ApiException(
        response.message ?? '$operation 失败',
        response.code,
      );
    }
  }

  Future<ApiResponse<List<Ticket>>> fetchTickets() async {
    const path = '/api/v1/user/ticket/fetch';
    try {
      final result = await _httpService.getRequest(path);
      TicketDebug.record(result, path);
      final response = ApiResponse.fromJson(
        result,
        (json) => (json as List<dynamic>)
            .map((e) => Ticket.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
      _ensureSuccess(response, '获取工单列表');
      return response;
    } catch (e) {
      TicketDebug.recordError(e, path);
      if (e is XBoardException) rethrow;
      throw ApiException('V2Board 获取工单列表失败: $e');
    }
  }

  Future<ApiResponse<TicketDetail>> getTicketDetail(int ticketId) async {
    final path = '/api/v1/user/ticket/fetch?id=$ticketId';
    try {
      final result = await _httpService.getRequest(path);
      TicketDebug.record(result, path);
      final response = ApiResponse.fromJson(result, (json) {
        final data = json as Map<String, dynamic>;
        const candidates = ['messages', 'message', 'replies', 'reply', 'chat', 'contents'];
        if (!candidates.any((k) => data[k] != null)) {
          data['messages'] = [];
        }
        return TicketDetail.fromJson(data);
      });
      _ensureSuccess(response, '获取工单详情');
      return response;
    } catch (e) {
      TicketDebug.recordError(e, path);
      if (e is XBoardException) rethrow;
      throw ApiException('V2Board 获取工单详情失败: $e');
    }
  }

  Future<ApiResponse<Ticket?>> createTicket({
    required String subject,
    required int level,
    required String message,
  }) async {
    const path = '/api/v1/user/ticket/save';
    try {
      final result = await _httpService.postRequest(
        path,
        {
          'subject': subject,
          'level': level,
          'message': message,
        },
      );
      TicketDebug.record(result, path);
      final response = ApiResponse.fromJson(result, (json) {
        if (json is Map<String, dynamic>) return Ticket.fromJson(json);
        return null;
      });
      _ensureSuccess(response, '创建工单');
      return response;
    } catch (e) {
      TicketDebug.recordError(e, path);
      if (e is XBoardException) rethrow;
      throw ApiException('V2Board 创建工单失败: $e');
    }
  }

  Future<ApiResponse<void>> replyTicket({
    required int ticketId,
    required String message,
  }) async {
    const path = '/api/v1/user/ticket/reply';
    try {
      final result = await _httpService.postRequest(
        path,
        {'id': ticketId, 'message': message},
      );
      TicketDebug.record(result, path);
      final response = ApiResponse.fromJson(result, (json) {});
      _ensureSuccess(response, '回复工单');
      return response;
    } catch (e) {
      TicketDebug.recordError(e, path);
      if (e is XBoardException) rethrow;
      throw ApiException('V2Board 回复工单失败: $e');
    }
  }

  Future<ApiResponse<void>> closeTicket(int ticketId) async {
    const path = '/api/v1/user/ticket/close';
    try {
      final result = await _httpService.postRequest(
        path,
        {'id': ticketId},
      );
      TicketDebug.record(result, path);
      final response = ApiResponse.fromJson(result, (json) {});
      _ensureSuccess(response, '关闭工单');
      return response;
    } catch (e) {
      TicketDebug.recordError(e, path);
      if (e is XBoardException) rethrow;
      throw ApiException('V2Board 关闭工单失败: $e');
    }
  }
}
