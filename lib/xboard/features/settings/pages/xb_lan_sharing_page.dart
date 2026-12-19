import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 局域网共享（复刻原版 LAN Sharing：开关 + 端口 + 本机地址）
class XbLanSharingPage extends ConsumerStatefulWidget {
  const XbLanSharingPage({super.key});

  @override
  ConsumerState<XbLanSharingPage> createState() => _XbLanSharingPageState();
}

class _XbLanSharingPageState extends ConsumerState<XbLanSharingPage> {
  late final TextEditingController _portController;
  List<String> _addresses = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    final port = ref.read(patchClashConfigProvider).mixedPort;
    _portController = TextEditingController(text: '$port');
    _loadAddresses();
  }

  @override
  void dispose() {
    _portController.dispose();
    super.dispose();
  }

  /// 蜂窝 / 虚拟网卡（TUN、PPP、运营商 NAT）不是局域网地址，要排除
  static const _skipInterfaceHints = [
    'tun',
    'utun',
    'ppp',
    'rmnet',
    'ccmni',
    'clat',
    'v4-',
    'v6-',
    'dummy',
    'ipsec',
    'pdp',
  ];

  static bool _isPrivateIPv4(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final nums = parts.map(int.tryParse).toList();
    if (nums.contains(null)) return false;
    final a = nums[0]!, b = nums[1]!;
    if (a == 10) return true; // 10.0.0.0/8
    if (a == 192 && b == 168) return true; // 192.168.0.0/16
    if (a == 172 && b >= 16 && b <= 31) return true; // 172.16.0.0/12
    return false;
  }

  /// 只取真正的局域网地址：优先 Wi-Fi / 有线网卡，按网段排序
  Future<void> _loadAddresses() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final scored = <({int score, String ip})>[];
      for (final item in interfaces) {
        final name = item.name.toLowerCase();
        if (_skipInterfaceHints.any(name.contains)) continue;
        for (final addr in item.addresses) {
          final ip = addr.address;
          if (addr.isLoopback) continue;
          if (!_isPrivateIPv4(ip)) continue;
          var score = 0;
          if (name.contains('wlan') ||
              name.contains('wifi') ||
              name.contains('swlan') ||
              name.contains('ap')) {
            score += 40;
          }
          if (name.contains('eth')) score += 30;
          if (ip.startsWith('192.168.')) {
            score += 20;
          } else if (ip.startsWith('172.')) {
            score += 15;
          } else {
            score += 5;
          }
          scored.add((score: score, ip: ip));
        }
      }
      scored.sort((a, b) => b.score.compareTo(a.score));
      final list = scored.map((e) => e.ip).toSet().toList();
      if (mounted) setState(() => _addresses = list);
    } catch (_) {}
  }

  void _savePort() {
    final value = int.tryParse(_portController.text.trim());
    if (value == null || value < 1024 || value > 65535) {
      setState(() => _error = context.xb(
          '端口需在 1024–65535 之间', 'Port must be between 1024 and 65535'));
      return;
    }
    setState(() => _error = null);
    ref.read(patchClashConfigProvider.notifier).updateState(
          (state) => state.copyWith(mixedPort: value),
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.xb('端口已更新为 $value', 'Port updated to $value')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    final config = ref.watch(patchClashConfigProvider);
    final enabled = config.allowLan;
    final port = config.mixedPort;
    final host = _addresses.isEmpty ? '—' : _addresses.first;

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('局域网共享', 'LAN Sharing')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbNotice(
                  text: context.xb(
                    '开启后，同一 Wi-Fi 下的电视、平板、另一台电脑可以把代理设置为下面显示的地址和端口，共用这条线路。',
                    'When enabled, other devices on the same Wi-Fi can point their proxy to the address and port below and share this connection.',
                  ),
                  icon: Icons.wifi_tethering_rounded,
                ),
                XbSectionTitle(context.xb('开关', 'Switch')),
                XbCard(
                  padding: EdgeInsets.zero,
                  child: XbRow(
                    icon: Icons.wifi_tethering_rounded,
                    colorA: const Color(0xFF4DB6AC),
                    colorB: const Color(0xFF00695C),
                    title: context.xb('允许局域网连接', 'Allow LAN connections'),
                    subtitle: enabled
                        ? context.xb(
                            '已开启，其他设备可以接入', 'On, other devices can connect')
                        : context.xb('已关闭，仅本机可用', 'Off, this device only'),
                    showArrow: false,
                    trailing: XbSwitch(
                      value: enabled,
                      onChanged: (v) => ref
                          .read(patchClashConfigProvider.notifier)
                          .updateState((s) => s.copyWith(allowLan: v)),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                XbSectionTitle(context.xb('代理端口', 'Proxy Port')),
                XbCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: XbField(
                              controller: _portController,
                              hint: '${config.mixedPort}',
                            ),
                          ),
                          const SizedBox(width: 10),
                          XbSoftButton(
                            label: context.xb('保存', 'Save'),
                            onTap: _savePort,
                            height: 44,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error ??
                            context.xb(
                              'HTTP / SOCKS5 共用此端口，当前：$port',
                              'HTTP / SOCKS5 share this port, current: $port',
                            ),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _error == null
                              ? XbColors.textSub
                              : XbColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                XbSectionTitle(
                  context.xb('其他设备这样填', 'Use on other devices'),
                  trailing: GestureDetector(
                    onTap: _loadAddresses,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh_rounded,
                            size: 14, color: XbColors.textSub),
                        const SizedBox(width: 3),
                        Text(context.xb('重新检测', 'Rescan'),
                            style: TextStyle(
                                fontSize: 11.5, color: XbColors.textSub)),
                      ],
                    ),
                  ),
                ),
                XbCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _kv(context, 'HTTP / HTTPS', '$host:$port'),
                      const SizedBox(height: 10),
                      _kv(context, 'SOCKS5', '$host:$port'),
                      const SizedBox(height: 10),
                      _kv(
                          context,
                          context.xb('状态', 'Status'),
                          enabled
                              ? context.xb('已开启', 'Enabled')
                              : context.xb('未开启', 'Disabled')),
                      if (_addresses.isEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          context.xb(
                            '没取到局域网地址：请先连上 Wi-Fi（蜂窝网络、VPN/TUN 地址不能给其他设备用），再点右上角「重新检测」。',
                            'No LAN address found: connect to Wi-Fi first (cellular and VPN/TUN addresses cannot be used by other devices), then tap "Rescan" above.',
                          ),
                          style: TextStyle(
                              fontSize: 11, height: 1.5, color: XbColors.warn),
                        ),
                      ],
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

  Widget _kv(BuildContext context, String k, String v) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 108,
          child:
              Text(k, style: TextStyle(fontSize: 12, color: XbColors.textSub)),
        ),
        Expanded(
          child: Text(
            v,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: XbColors.text,
            ),
          ),
        ),
      ],
    );
  }
}
