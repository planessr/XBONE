import 'package:crisp_chat/crisp_chat.dart';
import 'package:fl_clash/xboard/config/utils/config_file_loader.dart';
import 'package:fl_clash/xboard/core/core.dart';

// 初始化文件级日志器
final _logger = FileLogger('crisp_service.dart');

/// Crisp 原生在线客服封装
///
/// - Website ID 从打包配置 `xboard.config.yaml` 的 `crisp_website_id` 读取，
///   未配置时回退到内置默认 ID。
/// - 未接入 Firebase，关闭离线推送；实时聊天收发消息不受影响。
class CrispService {
  static const String _defaultWebsiteId =
      'f8137d25-bda9-442d-956d-a78fe8461088';

  /// 当前生效的 Crisp Website ID（已去空白）。
  static Future<String> get websiteId async {
    try {
      final id = await ConfigFileLoaderHelper.getCrispWebsiteId();
      return id.trim();
    } catch (e) {
      _logger.error('读取 Crisp Website ID 失败，使用默认值', e);
      return _defaultWebsiteId;
    }
  }

  /// 是否启用客服（ID 非空即启用）。
  static Future<bool> get isAvailable async => (await websiteId).isNotEmpty;

  /// 打开 Crisp 原生聊天窗口。
  ///
  /// [email] 当前登录用户邮箱；[nickName] 用户昵称（取不到可传 null）。
  /// 任何异常都在内部兜底，不向上抛出，避免点击客服按钮导致页面崩溃。
  static Future<void> openChat({String? email, String? nickName}) async {
    final id = await websiteId;
    if (id.isEmpty) {
      _logger.warning('Crisp Website ID 为空，未启用客服');
      return;
    }

    try {
      final trimmedEmail = email?.trim() ?? '';
      final trimmedNick = nickName?.trim() ?? '';

      final crispUser = User(
        email: trimmedEmail.isNotEmpty ? trimmedEmail : null,
        nickName: trimmedNick.isNotEmpty ? trimmedNick : null,
      );

      final config = CrispConfig(
        websiteID: id,
        user: crispUser,
        // 未接入 Firebase，关闭推送通知，避免缺少推送配置导致报错。
        enableNotifications: false,
      );

      _logger.info(
          '打开 Crisp 客服，用户邮箱: ${trimmedEmail.isEmpty ? "未登录" : trimmedEmail}');
      await FlutterCrispChat.openCrispChat(config: config);
    } catch (e, st) {
      _logger.error('打开 Crisp 客服失败', e, st);
    }
  }
}
