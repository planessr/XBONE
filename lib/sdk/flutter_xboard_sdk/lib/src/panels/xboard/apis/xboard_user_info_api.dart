import '../../../core/http/http_service.dart';
import '../models/xboard_user_info_models.dart';
import '../../../core/models/api_response.dart';
import '../../../core/exceptions/xboard_exceptions.dart';
import '../../../core/user/admin_status.dart';
import '../../../core/logging/sdk_logger.dart';

/// 判断字段值是否表示“是管理员”。
bool _isTruthy(dynamic value) {
  if (value == true) return true;
  if (value == 1) return true;
  if (value == '1' || value == 'true' || value == 'admin') return true;
  return false;
}

/// 从用户信息原始 JSON 中兼容提取管理员标识。
/// 返回 null 表示接口未下发可识别的角色字段。
bool? _extractAdminFlag(Map<String, dynamic> json) {
  if (json['is_admin'] != null) return _isTruthy(json['is_admin']);
  if (json['staff'] != null) return _isTruthy(json['staff']);
  if (json['admin'] != null) return _isTruthy(json['admin']);
  if (json['isAdmin'] != null) return _isTruthy(json['isAdmin']);
  final role = json['role'];
  if (role != null) {
    if (role is int) return role == 1;
    if (role is String) {
      return role == 'admin' || role == 'administrator' || role == 'staff';
    }
  }
  return null;
}

/// XBoard 用户信息 API 实现
class XBoardUserInfoApi {
  final HttpService _httpService;

  XBoardUserInfoApi(this._httpService);

  Future<ApiResponse<UserInfo>> getUserInfo() async {
    try {
      final result = await _httpService.getRequest('/api/v1/user/info');

      // 旁路解析接口下发的角色字段：记录字段名并提取管理员标识。
      final rawData = result['data'];
      if (rawData is Map<String, dynamic>) {
        AdminStatus.rawDataKeys = rawData.keys.toList();
        AdminStatus.isAdminFromApi = _extractAdminFlag(rawData);
        SdkLogger.i(
          '用户信息角色探针: 字段=${rawData.keys.toList()}, '
          'isAdminFromApi=${AdminStatus.isAdminFromApi}',
        );
      }

      return ApiResponse.fromJson(
        result,
        (json) => UserInfo.fromJson(json as Map<String, dynamic>),
      );
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('获取用户信息失败: $e');
    }
  }

  Future<ApiResponse<bool>> validateToken() async {
    try {
      final result = await _httpService.getRequest('/api/v1/user/getSubscribe');
      // 如果能成功获取订阅信息，说明token有效
      return ApiResponse.fromJson(result, (json) => json['subscribe_url'] != null);
    } catch (e) {
      // 如果请求失败（401等），说明token无效
      return ApiResponse(
        success: false,
        message: 'Token validation failed',
        data: false,
      );
    }
  }

  Future<ApiResponse<String?>> getSubscriptionLink() async {
    try {
      final result = await _httpService.getRequest('/api/v1/user/getSubscribe');
      return ApiResponse.fromJson(result, (json) => json['subscribe_url'] as String?);
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('获取订阅链接失败: $e');
    }
  }

  Future<ApiResponse<String?>> resetSubscriptionLink() async {
    try {
      final result = await _httpService.getRequest('/api/v1/user/resetSecurity');
      return ApiResponse.fromJson(result, (json) => json as String?);
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('重置订阅链接失败: $e');
    }
  }

  Future<ApiResponse<void>> toggleTrafficReminder(bool value) async {
    try {
      final result = await _httpService.postRequest('/api/v1/user/update', {
        'remind_traffic': value ? 1 : 0,
      });
      return ApiResponse.fromJson(result, (json) {});
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('切换流量提醒失败: $e');
    }
  }

  Future<ApiResponse<void>> toggleExpireReminder(bool value) async {
    try {
      final result = await _httpService.postRequest('/api/v1/user/update', {
        'remind_expire': value ? 1 : 0,
      });
      return ApiResponse.fromJson(result, (json) {});
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('切换到期提醒失败: $e');
    }
  }
  Future<ApiResponse<void>> updateUserInfo(Map<String, dynamic> data) async {
    try {
      final result = await _httpService.postRequest('/api/v1/user/update', data);
      return ApiResponse.fromJson(result, (json) {});
    } catch (e) {
      if (e is XBoardException) rethrow;
      throw ApiException('更新用户信息失败: $e');
    }
  }
}
