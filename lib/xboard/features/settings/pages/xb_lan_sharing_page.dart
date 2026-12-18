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

  Future<void> _loadAddresses() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final list = <String>[];
      for (final item in interfaces) {
        for (final addr in item.addresses) {
          if (addr.isLoopback) continue;
          list.add(addr.address);
        }
      }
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
                XbSectionTitle(context.xb('其他设备这样填', 'Use on other devices')),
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
