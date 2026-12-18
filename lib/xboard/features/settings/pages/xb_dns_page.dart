import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// DNS 设置页（复刻 DNS Settings）：远程/直连 DNS、Fake-IP、IPv6
class XbDnsPage extends ConsumerWidget {
  const XbDnsPage({super.key});

  static const _presets = [
    ('223.5.5.5', '阿里 AliDNS'),
    ('119.29.29.29', '腾讯 DNSPod'),
    ('114.114.114.114', '114 DNS'),
    ('8.8.8.8', 'Google'),
    ('1.1.1.1', 'Cloudflare'),
  ];

  static const _directPresets = [
    ('223.5.5.5', '阿里 AliDNS'),
    ('119.29.29.29', '腾讯 DNSPod'),
    ('114.114.114.114', '114 DNS'),
    ('180.76.76.76', '百度 Baidu'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dns = ref.watch(patchClashConfigProvider.select((s) => s.dns));
    final notifier = ref.read(patchClashConfigProvider.notifier);

    void updateRemote(String ip) {
      final list = [...dns.nameserver];
      if (list.contains(ip)) {
        if (list.length <= 1) return;
        list.remove(ip);
      } else {
        list.add(ip);
      }
      notifier.updateState((s) => s.copyWith.dns(nameserver: list));
    }

    void updateDirect(String ip) {
      final list = [...dns.defaultNameserver];
      if (list.contains(ip)) {
        if (list.length <= 1) return;
        list.remove(ip);
      } else {
        list.add(ip);
      }
      notifier.updateState((s) => s.copyWith.dns(defaultNameserver: list));
    }

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('DNS 设置', 'DNS Settings')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbNotice(
                  text: context.xb(
                    'DNS 负责把域名（例如 google.com）转换成服务器地址。默认配置已针对国内网络优化，页面能正常打开就无需修改。',
                    'DNS translates domain names into server addresses. The defaults are already optimized; if pages load fine, no need to change them.',
                  ),
                  icon: Icons.lightbulb_outline_rounded,
                ),
                XbSectionTitle(context.xb('DNS 服务器', 'DNS servers')),
                XbCard(
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const XbIconBlock(
                            icon: Icons.travel_explore_rounded,
                            colorA: Color(0xFF7C5CFF),
                            colorB: Color(0xFF4A3FC8),
                            size: 34,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              context.xb('远程 DNS', 'Remote DNS'),
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: XbColors.text),
                            ),
                          ),
                          XbSwitch(
                            value: dns.enable,
                            onChanged: (v) => notifier.updateState(
                              (s) => s.copyWith.dns(enable: v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.xb('用于走代理的站点，经由服务器解析，结果更准确。',
                            'Used for proxied sites; queried through the server.'),
                        style: const TextStyle(
                            fontSize: 10.5,
                            height: 1.45,
                            color: XbColors.textSub),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in _presets)
                            XbChip(
                              label: p.$2,
                              selected: dns.nameserver.contains(p.$1),
                              onTap: () => updateRemote(p.$1),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(
                          thickness: 1,
                          color: Colors.white.withValues(alpha: 0.06)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const XbIconBlock(
                            icon: Icons.home_work_rounded,
                            colorA: Color(0xFF2DD4BF),
                            colorB: Color(0xFF0D9488),
                            size: 34,
                          ),
                          const SizedBox(width: 11),
                          Text(
                            context.xb('直连 DNS', 'Direct DNS'),
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: XbColors.text),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.xb('用于直连站点，可多选，并发查询取最快结果。',
                            'Used for direct sites. Select multiple to query in parallel.'),
                        style: const TextStyle(
                            fontSize: 10.5,
                            height: 1.45,
                            color: XbColors.textSub),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in _directPresets)
                            XbChip(
                              label: p.$2,
                              selected: dns.defaultNameserver.contains(p.$1),
                              onTap: () => updateDirect(p.$1),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                XbSectionTitle(context.xb('速度', 'Speed')),
                XbCard(
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const XbIconBlock(
                        icon: Icons.bolt_rounded,
                        colorA: Color(0xFFFFB020),
                        colorB: Color(0xFFF97316),
                        size: 36,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.xb(
                                  'Fake-IP（FakeDNS）', 'Fake-IP (FakeDNS)'),
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: XbColors.text),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.xb(
                                '跳过真实解析，页面打开更快；个别应用连不上时再关掉。',
                                'Skips real lookups so pages open faster; turn it off if some apps cannot connect.',
                              ),
                              style: const TextStyle(
                                  fontSize: 10.5,
                                  height: 1.45,
                                  color: XbColors.textSub),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      XbSwitch(
                        value: dns.enhancedMode == DnsMode.fakeIp,
                        onChanged: (v) => notifier.updateState(
                          (s) => s.copyWith.dns(
                            enhancedMode:
                                v ? DnsMode.fakeIp : DnsMode.redirHost,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                XbCard(
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                  child: Row(
                    children: [
                      const XbIconBlock(
                        icon: Icons.alt_route_rounded,
                        colorA: Color(0xFF4FA8FF),
                        colorB: Color(0xFF2563EB),
                        size: 36,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.xb('IPv6 解析', 'IPv6 resolution'),
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: XbColors.text),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.xb('允许解析并返回 IPv6 地址',
                                  'Allow resolving IPv6 addresses'),
                              style: const TextStyle(
                                  fontSize: 10.5, color: XbColors.textSub),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      XbSwitch(
                        value: dns.ipv6,
                        onChanged: (v) => notifier.updateState(
                          (s) => s.copyWith.dns(ipv6: v),
                        ),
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
