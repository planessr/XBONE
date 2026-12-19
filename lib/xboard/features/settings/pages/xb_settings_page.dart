import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/features/update_check/providers/update_check_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 设置页（复刻原版 Settings：连接 / 外观 / 高级）
class XbSettingsPage extends ConsumerWidget {
  const XbSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    final app = ref.watch(appSettingProvider);
    final theme = ref.watch(themeSettingProvider);
    final clash = ref.watch(patchClashConfigProvider);

    final themeIndex = switch (theme.themeMode) {
      ThemeMode.light => 0,
      ThemeMode.dark => 1,
      ThemeMode.system => 2,
    };
    final locale = app.locale;
    final langIndex = locale == 'zh' ? 1 : (locale == 'en' ? 2 : 0);

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('设置', 'Settings')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbSectionTitle(context.xb('连接', 'Connection')),
                XbCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      XbRow(
                        icon: Icons.flash_on_rounded,
                        colorA: const Color(0xFFFFB74D),
                        colorB: const Color(0xFFF57C00),
                        title: context.xb('启动时自动连接', 'Connect on Launch'),
                        subtitle: context.xb('打开应用时自动连接代理',
                            'Connect automatically when you open the app'),
                        showArrow: false,
                        trailing: XbSwitch(
                          value: app.autoRun,
                          onChanged: (v) => ref
                              .read(appSettingProvider.notifier)
                              .updateState((s) => s.copyWith(autoRun: v)),
                        ),
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.power_settings_new_rounded,
                        colorA: const Color(0xFF4DD0E1),
                        colorB: const Color(0xFF00897B),
                        title: context.xb('开机自启', 'Launch at Startup'),
                        subtitle: context.xb('开机后在后台自动运行',
                            'Run in the background when the computer starts'),
                        showArrow: false,
                        trailing: XbSwitch(
                          value: app.autoLaunch,
                          onChanged: (v) => ref
                              .read(appSettingProvider.notifier)
                              .updateState((s) => s.copyWith(autoLaunch: v)),
                        ),
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.wifi_tethering_rounded,
                        colorA: const Color(0xFF4DB6AC),
                        colorB: const Color(0xFF00695C),
                        title: context.xb('局域网共享', 'LAN Sharing'),
                        subtitle: clash.allowLan
                            ? context.xb('已开启 · 端口 ${clash.mixedPort}',
                                'On · port ${clash.mixedPort}')
                            : context.xb('同一 Wi-Fi 下的电视/平板也能走代理',
                                'Let other devices on the same Wi-Fi use the connection'),
                        onTap: () => context.push('/lan-sharing'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                XbSectionTitle(context.xb('外观', 'Appearance')),
                XbCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        child: Row(
                          children: [
                            const XbIconBlock(
                              icon: Icons.palette_rounded,
                              colorA: Color(0xFFC084FC),
                              colorB: Color(0xFF7C3AED),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(context.xb('主题', 'Theme'),
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: XbColors.text)),
                            ),
                            SizedBox(
                              width: 176,
                              child: XbSegmented(
                                selected: themeIndex,
                                labels: [
                                  context.xb('浅色', 'Light'),
                                  context.xb('深色', 'Dark'),
                                  context.xb('系统', 'System'),
                                ],
                                onChanged: (i) {
                                  final mode = i == 0
                                      ? ThemeMode.light
                                      : (i == 1
                                          ? ThemeMode.dark
                                          : ThemeMode.system);
                                  final light = mode == ThemeMode.light ||
                                      (mode == ThemeMode.system &&
                                          MediaQuery.of(context)
                                                  .platformBrightness ==
                                              Brightness.light);
                                  XbColors.apply(light: light);
                                  ref
                                      .read(xbThemeTickProvider.notifier)
                                      .state++;
                                  ref
                                      .read(themeSettingProvider.notifier)
                                      .updateState(
                                          (s) => s.copyWith(themeMode: mode));
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.translate_rounded,
                        colorA: const Color(0xFF4FA8FF),
                        colorB: const Color(0xFF2563EB),
                        title: context.xb('语言', 'Language'),
                        subtitle: langIndex == 0
                            ? context.xb('跟随系统', 'System default')
                            : (langIndex == 1 ? '简体中文' : 'English'),
                        onTap: () => _pickLanguage(context, ref),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                XbSectionTitle(
                  context.xb('高级', 'Advanced'),
                  trailing: Text(
                    context.xb('默认即可', 'Defaults work for most people'),
                    style: XbText.tiny,
                  ),
                ),
                XbCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      XbRow(
                        icon: Icons.route_rounded,
                        colorA: const Color(0xFF818CF8),
                        colorB: const Color(0xFF5145CD),
                        title: context.xb('路由规则', 'Routing Rules'),
                        subtitle: context.xb('设置哪些站点/应用直连',
                            'Choose which sites or apps connect directly'),
                        onTap: () => context.push('/routing'),
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.dns_rounded,
                        colorA: const Color(0xFF34D399),
                        colorB: const Color(0xFF059669),
                        title: context.xb('DNS 设置', 'DNS'),
                        subtitle: context.xb('远程 / 直连 DNS、Fake-IP',
                            'Remote / direct DNS, Fake-IP'),
                        onTap: () => context.push('/dns'),
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.settings_ethernet_rounded,
                        colorA: const Color(0xFFFF9F68),
                        colorB: const Color(0xFFEA580C),
                        title: context.xb('连接模式与端口', 'Connection Mode & Ports'),
                        subtitle: context.xb('VPN / 系统代理切换，本地端口设置',
                            'Switch between VPN and system proxy, set local ports'),
                        onTap: () => context.push('/connection-mode'),
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.system_update_rounded,
                        colorA: const Color(0xFF2DD4BF),
                        colorB: const Color(0xFF0D9488),
                        title: context.xb('检查更新', 'Check for Updates'),
                        subtitle: 'v2.6.1',
                        onTap: () async {
                          await ref
                              .read(updateCheckProvider.notifier)
                              .refresh();
                        },
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.info_rounded,
                        colorA: const Color(0xFF94A3B8),
                        colorB: const Color(0xFF475569),
                        title: context.xb('关于 XBONE', 'About XBONE'),
                        subtitle: 'v2.6.1 · wk.xbone.fyi',
                        onTap: () => _showAbout(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Divider(
        height: 1,
        thickness: 1,
        indent: 62,
        color: XbColors.outline,
      );

  Future<void> _pickLanguage(BuildContext context, WidgetRef ref) async {
    final current = ref.read(appSettingProvider).locale;
    final value = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: XbColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            for (final item in const [
              ('', '跟随系统 / System'),
              ('zh', '简体中文'),
              ('en', 'English'),
            ])
              ListTile(
                title: Text(item.$2,
                    style: TextStyle(fontSize: 14, color: XbColors.text)),
                trailing: (current ?? '') == item.$1
                    ? Icon(Icons.check_rounded, size: 20, color: XbColors.ok)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(item.$1),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (value == null) return;
    ref
        .read(appSettingProvider.notifier)
        .updateState((s) => s.copyWith(locale: value.isEmpty ? null : value));
  }

  Future<void> _showAbout(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: XbColors.card,
        title:
            Text('XBONE', style: TextStyle(fontSize: 16, color: XbColors.text)),
        content: Text(
          dialogContext.xb(
            '版本 v2.6.1\n官网：wk.xbone.fyi\n节点与订阅由 subscriberaddress.xbone.fyi 下发',
            'Version v2.6.1\nWebsite: wk.xbone.fyi\nNodes & subscription served by subscriberaddress.xbone.fyi',
          ),
          style: TextStyle(fontSize: 12.5, color: XbColors.textSub),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.xb('知道了', 'OK')),
          ),
        ],
      ),
    );
  }
}
