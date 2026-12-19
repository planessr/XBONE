import 'package:flutter/material.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/xboard/core/core.dart';
import 'package:fl_clash/xboard/config/utils/config_file_loader.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/theme_dialog.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart' show AdminStatus;

final _logger = FileLogger('settings_card.dart');

/// 个人中心 / 设置卡片：主题切换（所有人可见）、运行日志导出（仅管理员可见）。
class SettingsCard extends ConsumerStatefulWidget {
  const SettingsCard({super.key});

  @override
  ConsumerState<SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends ConsumerState<SettingsCard> {
  bool _isAdmin = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _checkAdmin();
  }

  /// 判定当前账号是否为管理员。
  /// 优先采用用户信息接口下发的角色标识；接口未下发可识别字段时，回退邮箱白名单。
  Future<void> _checkAdmin() async {
    bool admin = false;
    List<String> emails = [];
    String email = '';
    try {
      final security = await ConfigFileLoaderHelper.getSecurityConfig();
      final raw = security['admin_emails'];
      if (raw is List) {
        emails = raw
            .map((e) => e.toString().toLowerCase().trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
      // 邮箱优先取用户信息，回退认证状态里保存的邮箱。
      final stateEmail =
          ref.read(xboardUserProvider).email?.toLowerCase().trim() ?? '';
      final infoEmail =
          ref.read(userInfoProvider)?.email?.toLowerCase().trim() ?? '';
      email = infoEmail.isNotEmpty ? infoEmail : stateEmail;

      final apiFlag = AdminStatus.isAdminFromApi;
      if (apiFlag == true) {
        admin = true;
      } else if (apiFlag == false) {
        admin = false;
      } else {
        admin = email.isNotEmpty && emails.contains(email);
      }
    } catch (e) {
      _logger.error('管理员判定失败', e);
      admin = false;
    }
    _logger.info(
      '管理员判定: email=$email, 白名单=$emails, apiFlag=${AdminStatus.isAdminFromApi}, admin=$admin',
    );
    if (mounted) {
      setState(() {
        _isAdmin = admin;
        _checking = false;
      });
    }
  }

  /// 导出运行日志到应用数据目录，并把日志尾部复制到剪贴板，便于反馈问题。
  Future<void> _exportLog(BuildContext context) async {
    try {
      final dir = await appPath.homeDirPath;
      final file = await FileLoggerImpl.instance?.exportTo(dir);
      final tail = await FileLoggerImpl.instance?.readTail(500);
      if (tail != null && tail.trim().isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: tail));
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            file != null
                ? '${context.xb('日志已导出，内容已复制到剪贴板', 'Logs exported and copied')}\n$file'
                : context.xb('暂无可导出的日志', 'No logs to export'),
          ),
          backgroundColor: file != null ? Colors.green : Colors.orange,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${context.xb('导出失败', 'Export failed')}: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 用户信息（含邮箱与接口角色标识）异步到达后重新判定管理员身份。
    ref.listen(userInfoProvider, (prev, next) {
      if (next != null) _checkAdmin();
    });
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.settings,
                    color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  context.xb('设置', 'Settings'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              dense: true,
              leading: const Icon(Icons.brightness_6),
              title: Text(context.xb('切换主题', 'Switch theme')),
              contentPadding: EdgeInsets.zero,
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => const ThemeDialog(),
                );
              },
            ),
            // 仅管理员可见日志导出入口
            if (!_checking && _isAdmin)
              ListTile(
                dense: true,
                leading: const Icon(Icons.bug_report_outlined),
                title: Text(context.xb('导出运行日志', 'Export logs')),
                subtitle: Text(context.xb(
                    '把订阅、解密等排障日志导出并复制', 'Export and copy diagnostic logs')),
                contentPadding: EdgeInsets.zero,
                onTap: () => _exportLog(context),
              ),
          ],
        ),
      ),
    );
  }
}
