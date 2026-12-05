import '../../../core/http/http_service.dart';
import '../models/xboard_ticket_models.dart';
import '../../../core/models/api_response.dart';
import '../../../core/exceptions/xboard_exceptions.dart';

/// XBoard 工单 API 实现
class XBoardTicketApi {
  final HttpService _httpService;

  XBoardTicketApi(this._httpService);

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
    try {
      final result = await _httpService.getRequest('/api/v1/user/ticket/fetch');
      final response = ApiResponse.fromJson(
        result,
        (json) => (json as List<dynamic>)
            .map((e) => Ticket.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
      _ensureSuccess(response, '获取工单列表');
      return response;
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('获取工单列表时发生错误: $e');
    }
  }

  Future<ApiResponse<Ticket?>> createTicket({
    required String subject,
    required int level,
    required String message,
  }) async {
    try {
      final result = await _httpService.postRequest('/api/v1/user/ticket/save', {
        'subject': subject,
        'message': message,
        'level': level,
      });
      // API可能返回bool表示成功，而不是返回Ticket对象
      final response = ApiResponse.fromJson(result, (json) {
        if (json is Map<String, dynamic>) {
          return Ticket.fromJson(json);
        }
        // 如果是bool或其他类型，返回null，表示创建成功但没有返回详情
        return null;
      });
      _ensureSuccess(response, '创建工单');
      return response;
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('创建工单时发生错误: $e');
    }
  }

  Future<ApiResponse<TicketDetail>> getTicketDetail(int ticketId) async {
    try {
      final result = await _httpService.getRequest('/api/v1/user/ticket/fetch?id=$ticketId');
      final response = ApiResponse.fromJson(result, (json) {
        // 确保对话列表字段存在且为列表（兼容 message / messages 两种键名）
        final data = json as Map<String, dynamic>;
        if (data['messages'] == null && data['message'] == null) {
          data['messages'] = [];
        }
        return TicketDetail.fromJson(data);
      });
      _ensureSuccess(response, '获取工单详情');
      return response;
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('获取工单详情时发生错误: $e');
    }
  }

  Future<ApiResponse<void>> replyTicket({
    required int ticketId,
    required String message,
  }) async {
    try {
      final result = await _httpService.postRequest('/api/v1/user/ticket/reply', {
        'id': ticketId,
        'message': message,
      });
      final response = ApiResponse.fromJson(result, (json) {});
      _ensureSuccess(response, '回复工单');
      return response;
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('回复工单失败: $e');
    }
  }

  Future<ApiResponse<void>> closeTicket(int ticketId) async {
    try {
      final result = await _httpService.postRequest('/api/v1/user/ticket/close', {
        'id': ticketId,
      });
      final response = ApiResponse.fromJson(result, (json) {});
      _ensureSuccess(response, '关闭工单');
      return response;
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('关闭工单时发生错误: $e');
    }
  }
}
