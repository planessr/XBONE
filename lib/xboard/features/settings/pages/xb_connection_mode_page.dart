import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 连接模式页（复刻 Connection Mode）：本地端口 / 系统代理 / VPN
class XbConnectionModePage extends ConsumerWidget {
  const XbConnectionModePage({super.key});

  Future<void> _apply(WidgetRef ref, String mode) async {
    final vpnNotifier = ref.read(vpnSettingProvider.notifier);
    final clashNotifier = ref.read(patchClashConfigProvider.notifier);
    switch (mode) {
      case 'local':
        vpnNotifier
            .updateState((s) => s.copyWith(enable: false, systemProxy: false));
        clashNotifier.updateState((s) => s.copyWith.tun(enable: false));
        break;
      case 'system':
        vpnNotifier
            .updateState((s) => s.copyWith(enable: false, systemProxy: true));
        clashNotifier.updateState((s) => s.copyWith.tun(enable: false));
        break;
      case 'vpn':
        vpnNotifier.updateState((s) => s.copyWith(enable: true));
        clashNotifier.updateState((s) => s.copyWith.tun(enable: true));
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tun = ref.watch(patchClashConfigProvider.select((s) => s.tun.enable));
    final vpnEnabled = ref.watch(vpnSettingProvider.select((s) => s.enable));
    final port = ref.watch(patchClashConfigProvider.select((s) => s.mixedPort));

    final current = tun ? 'vpn' : (vpnEnabled ? 'vpn' : 'local');

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('连接模式', 'Connection Mode')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbNotice(
                  text: context.xb(
                    'VPN 模式会把所有应用的流量交给客户端（浏览器、游戏、聊天、终端）。系统代理只影响遵循系统代理设置的程序。',
                    'VPN mode routes traffic from all apps through the client (browsers, games, chat, terminal). System proxy only affects apps that follow system proxy settings.',
                  ),
                  icon: Icons.info_outline_rounded,
                ),
                const SizedBox(height: 4),
                XbSectionTitle(context.xb('选择模式', 'Choose a mode')),
                _ModeCard(
                  icon: Icons.terminal_rounded,
                  colorA: const Color(0xFF4FA8FF),
                  colorB: const Color(0xFF2563EB),
                  title: context.xb('仅本地端口', 'Local port only'),
                  desc: context.xb(
                    '不修改系统网络设置，只开放本地代理端口，由各应用自行填写。适合开发者。',
                    'Doesn’t change any system network settings. Only opens a local proxy port that you enter in each app manually. For developers.',
                  ),
                  selected: current == 'local',
                  onTap: () => _apply(ref, 'local'),
                ),
                const SizedBox(height: 10),
                _ModeCard(
                  icon: Icons.desktop_windows_rounded,
                  colorA: const Color(0xFFE879F9),
                  colorB: const Color(0xFF9333EA),
                  title: context.xb('系统代理', 'System proxy'),
                  desc: context.xb(
                    '只影响浏览器和遵循系统代理的应用；游戏、部分应用和终端不覆盖。无需安装组件。',
                    'Only affects browsers and apps that follow system proxy; games, some apps and the terminal are not covered. No component needed.',
                  ),
                  selected: current == 'system',
                  onTap: () => _apply(ref, 'system'),
                ),
                const SizedBox(height: 10),
                _ModeCard(
                  icon: Icons.vpn_key_rounded,
                  colorA: XbColors.brandSoft,
                  colorB: const Color(0xFF4A3FC8),
                  title: context.xb('VPN 模式（推荐）', 'VPN mode (recommended)'),
                  desc: context.xb(
                    '也叫 TUN 模式（虚拟网卡）。所有应用的流量都会自动走代理；首次使用会请求安装 VPN 组件。',
                    'Also called TUN mode (virtual network). Traffic from all apps is routed automatically. The first time, you’ll be asked to authorize installing the VPN component.',
                  ),
                  selected: current == 'vpn',
                  onTap: () => _apply(ref, 'vpn'),
                  recommend: true,
                ),
                const SizedBox(height: 16),
                XbCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Row(
                    children: [
                      const Text('Local mixed port', style: XbText.label),
                      const Spacer(),
                      Text(
                        '$port',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: XbColors.text),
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
}

class _ModeCard extends StatelessWidget {
  final IconData icon;
  final Color colorA;
  final Color colorB;
  final String title;
  final String desc;
  final bool selected;
  final bool recommend;
  final VoidCallback onTap;

  const _ModeCard({
    required this.icon,
    required this.colorA,
    required this.colorB,
    required this.title,
    required this.desc,
    required this.selected,
    required this.onTap,
    this.recommend = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          gradient: selected ? XbColors.brandGradient : null,
          color: selected ? null : XbColors.card.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? Colors.transparent
                : Colors.white.withValues(alpha: 0.07),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            XbIconBlock(icon: icon, colorA: colorA, colorB: colorB, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : XbColors.text,
                          ),
                        ),
                      ),
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 18,
                        color: selected ? Colors.white : XbColors.textDim,
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    desc,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.5,
                      color:
                          selected ? const Color(0xFFE3E7FF) : XbColors.textSub,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
