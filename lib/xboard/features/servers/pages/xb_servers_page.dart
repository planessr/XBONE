import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/latency/latency.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_region.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 节点页：自动选择 / 负载均衡 分组卡 + 带国旗的节点列表（切换代理）
class XbServersPage extends ConsumerStatefulWidget {
  const XbServersPage({super.key});

  @override
  ConsumerState<XbServersPage> createState() => _XbServersPageState();
}

class _XbServersPageState extends ConsumerState<XbServersPage> {
  final Map<String, int> _tested = {};
  bool _testing = false;

  Future<void> _testAll(List<Proxy> nodes) async {
    if (_testing || nodes.isEmpty) return;
    setState(() => _testing = true);
    try {
      final result = await ref.read(latencyServiceProvider).testNodes(nodes);
      if (mounted) setState(() => _tested.addAll(result));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider);
    final groups = ref.watch(groupsProvider);
    final profile = ref.watch(currentProfileProvider);
    final visible = groups.where((g) => g.hidden != true).toList();
    final activeName = profile?.currentGroupName ?? '';
    Group? active = groups.getGroup(activeName);
    if (active == null && visible.isNotEmpty) active = visible.first;
    final nodes = (active?.all ?? const <Proxy>[])
        .where((p) => p.name.isNotEmpty)
        .toList();
    final testUrl = active?.testUrl ?? ref.watch(appSettingProvider).testUrl;

    return XbScaffold(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 14, 0),
            child: Row(
              children: [
                Text(context.xb('节点', 'Servers'), style: XbText.h1),
                const Spacer(),
                _ToolButton(
                  onSelected: (value) {
                    if (value == 'network') {
                      context.push('/servers/network-check');
                    } else if (value == 'unlock') {
                      context.push('/servers/unlock-check');
                    }
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                const _XbRefreshPill(),
                const Spacer(),
                GestureDetector(
                  onTap: () => _testAll(nodes),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      gradient: XbColors.brandGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_testing)
                          const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        else
                          const Icon(Icons.bolt_rounded,
                              size: 16, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          _testing
                              ? context.xb('测速中', 'Testing')
                              : context.xb('测速', 'Speed test'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
              children: [
                for (final group in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _GroupCard(
                      group: group,
                      isActive: group.name == active?.name,
                      selectedName: group.now ?? '',
                      testUrl: testUrl,
                      tested: _tested,
                      onTap: () => _selectGroup(groups, activeName, group),
                    ),
                  ),
                const SizedBox(height: 4),
                for (final node in nodes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _NodeCard(
                      proxy: node,
                      selected: active?.now == node.name,
                      testUrl: testUrl,
                      tested: _tested,
                      onTap: () => globalState.appController
                          .changeProxyDebounce(active!.name, node.name),
                    ),
                  ),
                if (nodes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(
                        context.xb('暂无节点，先刷新订阅',
                            'No servers yet, refresh the subscription'),
                        style:
                            TextStyle(fontSize: 12.5, color: XbColors.textSub),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _selectGroup(List<Group> groups, String activeName, Group target) {
    final main = groups.getGroup(activeName);
    if (main != null && main.all.any((p) => p.name == target.name)) {
      globalState.appController.changeProxyDebounce(main.name, target.name);
    }
  }
}

/// 工具（网络检测 / 解锁检测）
class _ToolButton extends StatelessWidget {
  final ValueChanged<String> onSelected;

  const _ToolButton({required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: '',
      color: XbColors.cardSoft,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      offset: const Offset(0, 44),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: XbColors.outline),
      ),
      onSelected: onSelected,
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'network',
          child: Text(context.xb('网络检测', 'Network Diagnostics'),
              style: TextStyle(fontSize: 13, color: XbColors.text)),
        ),
        PopupMenuItem<String>(
          value: 'unlock',
          child: Text(context.xb('解锁检测', 'Unlock Check'),
              style: TextStyle(fontSize: 13, color: XbColors.text)),
        ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: XbColors.fieldFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: XbColors.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.tune_rounded, size: 15, color: XbColors.textSub),
            const SizedBox(width: 6),
            Text(context.xb('工具', 'Tools'),
                style: TextStyle(fontSize: 12.5, color: XbColors.text)),
          ],
        ),
      ),
    );
  }
}

/// 刷新订阅
class _XbRefreshPill extends ConsumerStatefulWidget {
  const _XbRefreshPill();

  @override
  ConsumerState<_XbRefreshPill> createState() => _XbRefreshPillState();
}

class _XbRefreshPillState extends ConsumerState<_XbRefreshPill> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _loading
          ? null
          : () async {
              setState(() => _loading = true);
              try {
                await ref
                    .read(xboardUserProvider.notifier)
                    .refreshSubscriptionInfo();
                await globalState.appController.updateGroups();
              } finally {
                if (mounted) setState(() => _loading = false);
              }
            },
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: XbColors.fieldFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: XbColors.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _loading
                ? const SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.refresh_rounded,
                    size: 15, color: XbColors.textSub),
            const SizedBox(width: 6),
            Text(
              _loading
                  ? context.xb('更新中', 'Updating')
                  : context.xb('刷新订阅', 'Refresh'),
              style: TextStyle(fontSize: 12.5, color: XbColors.text),
            ),
          ],
        ),
      ),
    );
  }
}

/// 分组卡：自动选择 / 负载均衡
class _GroupCard extends ConsumerWidget {
  final Group group;
  final bool isActive;
  final String selectedName;
  final String testUrl;
  final Map<String, int> tested;
  final VoidCallback onTap;

  const _GroupCard({
    required this.group,
    required this.isActive,
    required this.selectedName,
    required this.testUrl,
    required this.tested,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = tested.containsKey(selectedName) && selectedName.isNotEmpty
        ? tested[selectedName]
        : (selectedName.isEmpty
            ? null
            : ref.watch(
                getDelayProvider(proxyName: selectedName, testUrl: testUrl)));
    final title = switch (group.type) {
      GroupType.URLTest => context.xb('自动选择', 'Auto Select'),
      GroupType.LoadBalance => context.xb('负载均衡', 'Load Balance'),
      GroupType.Fallback => context.xb('故障转移', 'Fallback'),
      GroupType.Relay => context.xb('链式代理', 'Relay'),
      GroupType.Selector => group.name,
    };
    final subtitle = switch (group.type) {
      GroupType.URLTest =>
        context.xb('自动连接延迟最低的节点', 'Connects to the fastest server'),
      GroupType.LoadBalance =>
        context.xb('流量分散到多个节点，更稳定', 'Spreads traffic across servers'),
      _ => selectedName,
    };

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
        decoration: BoxDecoration(
          gradient: isActive ? XbColors.brandGradient : null,
          color: isActive ? null : XbColors.cardFill,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: isActive ? Colors.transparent : XbColors.outline),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isActive
                    ? Colors.white.withValues(alpha: 0.22)
                    : XbColors.brandSoft.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 20,
                color: isActive ? Colors.white : XbColors.brandSoft,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: isActive ? Colors.white : XbColors.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isActive
                          ? Colors.white.withValues(alpha: 0.78)
                          : XbColors.textSub,
                    ),
                  ),
                ],
              ),
            ),
            if (delay != null) _DelayChip(delay: delay, onGradient: isActive),
            if (isActive) ...[
              const SizedBox(width: 8),
              const Icon(Icons.check_circle_rounded,
                  size: 18, color: Colors.white),
            ],
          ],
        ),
      ),
    );
  }
}

/// 节点卡：国旗 + 名称 + 协议 + 延迟
class _NodeCard extends ConsumerWidget {
  final Proxy proxy;
  final bool selected;
  final String testUrl;
  final Map<String, int> tested;
  final VoidCallback onTap;

  const _NodeCard({
    required this.proxy,
    required this.selected,
    required this.testUrl,
    required this.tested,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final region = XbRegion.of(proxy.name);
    final delay = tested.containsKey(proxy.name)
        ? tested[proxy.name]
        : ref.watch(getDelayProvider(proxyName: proxy.name, testUrl: testUrl));

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          color: selected
              ? XbColors.brand.withValues(alpha: XbColors.isLight ? 0.10 : 0.24)
              : XbColors.cardFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? XbColors.brandSoft : XbColors.outline,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: XbColors.isLight
                    ? const Color(0xFFF4F6FC)
                    : const Color(0xFF232A4A),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(region.flag, style: const TextStyle(fontSize: 21)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(region.flag, style: const TextStyle(fontSize: 11)),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          proxy.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: XbColors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${proxy.type.toUpperCase()} ${context.xb('协议', 'protocol')}',
                    style: TextStyle(fontSize: 11.5, color: XbColors.textSub),
                  ),
                ],
              ),
            ),
            if (delay != null) _DelayChip(delay: delay, onGradient: false),
            if (selected) ...[
              const SizedBox(width: 8),
              Icon(Icons.check_circle_rounded,
                  size: 17, color: XbColors.brandSoft),
            ],
          ],
        ),
      ),
    );
  }
}

/// 延迟胶囊
class _DelayChip extends StatelessWidget {
  final int delay;
  final bool onGradient;

  const _DelayChip({required this.delay, required this.onGradient});

  @override
  Widget build(BuildContext context) {
    final ok = delay > 0;
    final color = !ok
        ? XbColors.danger
        : (delay < 150
            ? XbColors.ok
            : (delay < 300 ? const Color(0xFFF5B23E) : XbColors.danger));
    final base = onGradient ? Colors.white : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: base.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.network_ping_rounded, size: 12, color: base),
          const SizedBox(width: 4),
          Text(
            ok ? '$delay ms' : context.xb('超时', 'Timeout'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: base,
            ),
          ),
        ],
      ),
    );
  }
}
