import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 路由规则页（复刻 Routing Rules）
class XbRoutingPage extends ConsumerWidget {
  const XbRoutingPage({super.key});

  Future<void> _editBypass(BuildContext context, WidgetRef ref) async {
    final current = ref.read(networkSettingProvider).bypassDomain.join(', ');
    final controller = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: XbColors.card,
        title: Text(
          dialogContext.xb('直连域名', 'Bypass domains'),
          style: const TextStyle(fontSize: 15, color: XbColors.text),
        ),
        content: TextField(
          controller: controller,
          maxLines: 6,
          style: const TextStyle(fontSize: 13, color: XbColors.text),
          decoration: InputDecoration(
            hintText: dialogContext.xb(
              '每行或用逗号分隔，例如 cn, lan',
              'One per line or comma separated, e.g. cn, lan',
            ),
            hintStyle: const TextStyle(fontSize: 12, color: XbColors.textDim),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.xb('取消', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text(dialogContext.xb('保存', 'Save')),
          ),
        ],
      ),
    );
    if (result == null) return;
    final list = result
        .split(RegExp(r'[,，\n]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    ref.read(networkSettingProvider.notifier).updateState(
          (state) => state.copyWith(bypassDomain: list),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    final vpn = ref.watch(vpnSettingProvider);
    final network = ref.watch(networkSettingProvider);
    final isDesktop =
        Platform.isMacOS || Platform.isWindows || Platform.isLinux;

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('路由规则', 'Routing Rules')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbNotice(
                  text: context.xb(
                    '客户端已内置规则与安全规则集。需要让特定站点走指定区域、节点或被拦截时，再添加自定义规则。',
                    'Built-in local and security rule sets are already bundled. Add custom rules only when you need specific sites routed to a region, server, or blocked.',
                  ),
                  icon: Icons.route_rounded,
                ),
                XbSectionTitle(
                    context.xb('内置路由与规则集', 'Built-in Routing & Rule Sets')),
                XbCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _SwitchRow(
                        icon: Icons.near_me_rounded,
                        colorA: const Color(0xFF2DD4BF),
                        colorB: const Color(0xFF0D9488),
                        title: context.xb(
                            '智能直连国内站点', 'Direct for local sites (Smart)'),
                        subtitle: context.xb(
                          '国内域名与 IP 直连，其余走节点',
                          'Local domains and IPs go direct, the rest go through the node',
                        ),
                        value: mode == Mode.rule,
                        onChanged: (v) {
                          globalState.appController
                              .changeMode(v ? Mode.rule : Mode.global);
                        },
                      ),
                      _divider(),
                      _SwitchRow(
                        icon: Icons.shield_rounded,
                        colorA: const Color(0xFF4FA8FF),
                        colorB: const Color(0xFF2563EB),
                        title: context.xb('绕过局域网', 'Bypass LAN'),
                        subtitle: context.xb('局域网与内网地址不走代理',
                            'LAN and private addresses skip the proxy'),
                        value: vpn.allowBypass,
                        onChanged: (v) {
                          ref.read(vpnSettingProvider.notifier).updateState(
                                (state) => state.copyWith(allowBypass: v),
                              );
                        },
                      ),
                      if (isDesktop) ...[
                        _divider(),
                        _SwitchRow(
                          icon: Icons.desktop_windows_rounded,
                          colorA: const Color(0xFFE879F9),
                          colorB: const Color(0xFF9333EA),
                          title: context.xb('系统代理', 'System proxy'),
                          subtitle: context.xb(
                            '接管浏览器与遵循系统代理的应用',
                            'Applies to browsers and apps that follow system proxy',
                          ),
                          value: network.systemProxy,
                          onChanged: (v) {
                            ref
                                .read(networkSettingProvider.notifier)
                                .updateState(
                                  (state) => state.copyWith(systemProxy: v),
                                );
                          },
                        ),
                      ],
                      _divider(),
                      XbRow(
                        icon: Icons.tune_rounded,
                        colorA: const Color(0xFFFFB020),
                        colorB: const Color(0xFFF97316),
                        title: context.xb('直连域名', 'Bypass domains'),
                        subtitle: network.bypassDomain.isEmpty
                            ? context.xb('未设置', 'Not set')
                            : '${network.bypassDomain.length} ${context.xb('条规则', 'rules')}',
                        trailing: const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Text('编辑 / Edit',
                              style: TextStyle(
                                  fontSize: 11, color: XbColors.brandSoft)),
                        ),
                        showArrow: false,
                        onTap: () => _editBypass(context, ref),
                      ),
                    ],
                  ),
                ),
                XbSectionTitle(context.xb('网络', 'Network')),
                XbCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      XbRow(
                        icon: Icons.dns_rounded,
                        colorA: const Color(0xFFC084FC),
                        colorB: const Color(0xFF7C3AED),
                        title: context.xb('DNS 设置', 'DNS settings'),
                        subtitle: context.xb('远程 / 直连 DNS、Fake-IP',
                            'Remote / direct DNS, Fake-IP'),
                        onTap: () => context.push('/dns'),
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.power_settings_new_rounded,
                        colorA: const Color(0xFF4FA8FF),
                        colorB: const Color(0xFF2563EB),
                        title: context.xb('连接模式', 'Connection mode'),
                        subtitle: context.xb('本地端口 / 系统代理 / VPN',
                            'Local port / System proxy / VPN'),
                        onTap: () => context.push('/connection-mode'),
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
        color: Colors.white.withValues(alpha: 0.05),
      );
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final Color colorA;
  final Color colorB;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.colorA,
    required this.colorB,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          XbIconBlock(icon: icon, colorA: colorA, colorB: colorB, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: XbColors.text)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 10.5, height: 1.45, color: XbColors.textSub)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          XbSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
