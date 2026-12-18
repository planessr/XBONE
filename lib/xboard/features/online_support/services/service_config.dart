import 'package:fl_clash/xboard/core/core.dart';
import 'package:fl_clash/xboard/config/core/service_locator.dart';
import 'package:fl_clash/xboard/config/internal/xboard_config_accessor.dart';
import 'package:fl_clash/xboard/config/services/online_support_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart';

// 初始化文件级日志器
final _logger = FileLogger('service_config.dart');

/// 客服系统服务配置
class CustomerSupportServiceConfig {
  static OnlineSupportService? _service;

  /// 初始化配置服务
  static void _initializeService() {
    if (_service == null) {
      try {
        _service = ServiceLocator.get<OnlineSupportService>();
      } catch (e) {
        _logger.error('Failed to get OnlineSupportService', e);
        // 服务不可用时，_service 保持为 null，将使用默认值
      }
    }
  }

  /// HTTP API 基础URL
  static String? get apiBaseUrl {
    _initializeService();
    final configured = _service?.getApiBaseUrl();
    if (configured != null && configured.trim().isNotEmpty) {
      return configured.trim();
    }
    // 远程客服地址未下发时，回退到面板地址的源站，避免拼出缺少 host 的相对路径
    return _fallbackPanelOrigin();
  }

  /// 取当前面板地址的源站（scheme://host[:port]）作为兜底
  static String? _fallbackPanelOrigin() {
    try {
      final accessor = ServiceLocator.get<XBoardConfigAccessor>();
      final panelUrl = accessor.getFirstPanelUrl();
      if (panelUrl == null || panelUrl.trim().isEmpty) {
        return null;
      }
      final uri = Uri.parse(panelUrl.trim());
      if (!uri.hasScheme || uri.host.isEmpty) {
        return null;
      }
      final port = uri.hasPort ? ':${uri.port}' : '';
      return '${uri.scheme}://${uri.host}$port';
    } catch (e) {
      _logger.error('获取面板回退地址失败', e);
      return null;
    }
  }

  /// WebSocket 基础URL
  static String? get wsBaseUrl {
    _initializeService();
    return _service?.getWebSocketBaseUrl();
  }

  /// 获取当前用户的认证Token
  static Future<String?> getUserToken() async {
    try {
      final token = await XBoardSDK.instance.getToken();
      _logger.debug('getUserToken() 获取到的token: $token');
      return token;
    } catch (e) {
      _logger.error('getUserToken() 获取token失败', e);
      // 如果获取失败，返回null
      return null;
    }
  }

  /// 检查配置服务是否可用
  static bool get isConfigServiceAvailable {
    _initializeService();
    return _service != null && _service!.hasAvailableConfig();
  }

  /// 获取配置统计信息（用于调试）
  static Map<String, dynamic> getConfigStats() {
    _initializeService();
    return _service?.getConfigStats() ??
        {
          'totalConfigs': 0,
          'hasApiConfig': false,
          'hasWebSocketConfig': false,
          'usingFallback': true,
        };
  }
}
