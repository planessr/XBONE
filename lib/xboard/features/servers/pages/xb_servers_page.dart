import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/latency/latency.dart';
import 'package:fl_clash/xboard/ui/xb_fake_delay.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_region.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 内置代理，不作为可选节点展示
const _kBuiltinProxyNames = {
  'DIRECT',
  'REJECT',
  'REJECT-DROP',
  'PASS',
  'COMPATIBLE',
  'GLOBAL',
};

const _kBuiltinProxyTypes = {
  'Direct',
  'Reject',
  'RejectDrop',
  'Pass',
  'Compatible',
  'Dns',
};

/// 「香港 · HK集群」这种带地区前缀的节点描述
String _withRegionLabel(BuildContext context, String name) {
  final region = XbRegion.of(name);
  if (region == XbRegion.unknown) return name;
  return '${region.labelIn(context)} · $name';
}

bool _isRealProxy(Proxy proxy) {
  if (proxy.name.isEmpty) return false;
  if (_kBuiltinProxyNames.contains(proxy.name.toUpperCase())) return false;
  return !_kBuiltinProxyTypes.contains(proxy.type);
}

/// 节点页：分组卡 + 该组节点，分组只取订阅真实存在的组
class XbServersPage extends ConsumerStatefulWidget {
  const XbServersPage({super.key});

  @override
  ConsumerState<XbServersPage> createState() => _XbServersPageState();
}

class _XbServersPageState extends ConsumerState<XbServersPage> {
  final Map<String, int> _tested = {};
  bool _testing = false;

  /// 当前展开的分组（一次只展开一个）
  String? _expanded;
  bool _expandedInit = false;

  /// 正在测速的节点名（单条测速按钮转圈用）
  final Set<String> _testingNames = {};

  /// 刚点下的节点：核心回包前先用它做选中态，避免点击后没反馈
  final Map<String, String> _localSelected = {};

  Future<void> _testAll(List<Proxy> nodes) async {
    if (_testing || nodes.isEmpty) return;
    setState(() => _testing = true);
    try {
      final result = await ref.read(latencyServiceProvider).testNodes(nodes);
      if (mounted) {
        setState(() => _tested.addAll(result));
        _syncGroupDelays();
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  /// 单条节点测速
  Future<void> _testOne(Proxy proxy) async {
    if (_testingNames.contains(proxy.name)) return;
    setState(() => _testingNames.add(proxy.name));
    try {
      final result = await ref.read(latencyServiceProvider).testNodes([proxy]);
      if (mounted) {
        setState(() => _tested.addAll(result));
        _syncGroupDelays();
      }
    } finally {
      if (mounted) setState(() => _testingNames.remove(proxy.name));
    }
  }

  Future<void> _refresh() async {
    await ref.read(xboardUserProvider.notifier).refreshSubscriptionInfo();
    await globalState.appController.updateGroups();
  }

  /// 分组自身的延迟写回全局延迟表。
  /// 首页「服务器」卡显示的是分组名（如「自动选择」），此前只写回了节点名，
  /// 所以首页一直停在旧值。这里按「分组当前选中的节点 → 该组最快节点」推出分组延迟。
  void _syncGroupDelays() {
    final groups = ref.read(currentGroupsStateProvider).value;
    if (groups == null || groups.isEmpty) return;
    final url = ref.read(appSettingProvider).testUrl;

    int? lookup(String name, int depth) {
      if (depth > 6) return null;
      final group = groups.getGroup(name);
      if (group == null) return _tested[name];
      final now = group.now;
      if (now != null && now.isNotEmpty) {
        final d = lookup(now, depth + 1);
        if (d != null && d > 0) return d;
      }
      int? min;
      for (final proxy in group.all) {
        final d = lookup(proxy.name, depth + 1);
        if (d != null && d > 0 && (min == null || d < min)) {
          min = d;
        }
      }
      return min;
    }

    final delays = <Delay>[];
    for (final group in groups) {
      final d = lookup(group.name, 0);
      if (d == null) continue;
      delays.add(Delay(name: group.name, url: url, value: d));
    }
    if (delays.isEmpty) return;
    try {
      globalState.appController.setDelays(delays);
    } catch (_) {}
  }

  /// 把分组递归解析到真正生效的节点名。
  ///
  /// 组的 now 还没回包时按「组内已测到的最低延迟」兜底，而不是订阅里的第一个节点，
  /// 否则会出现「自动选择」明明该走香港、界面却按日本算延迟的情况。
  String _resolvedName(List<Group> groups, Group group, String testUrl) {
    String fastest(Group g) {
      var best = '';
      var bestDelay = 1 << 30;
      for (final proxy in g.all) {
        if (groups.getGroup(proxy.name) != null) continue;
        final d = _tested[proxy.name] ??
            ref.watch(
              getDelayProvider(proxyName: proxy.name, testUrl: testUrl),
            );
        if (d != null && d > 0 && d < bestDelay) {
          bestDelay = d;
          best = proxy.name;
        }
      }
      if (best.isNotEmpty) return best;
      return g.all
          .map((p) => p.name)
          .firstWhere((n) => groups.getGroup(n) == null, orElse: () => '');
    }

    var name = _localSelected[group.name] ?? group.now ?? '';
    final seen = <String>{};
    for (var i = 0; i < 8; i++) {
      if (name.isEmpty) return '';
      final sub = groups.getGroup(name);
      if (sub == null) return name;
      if (!seen.add(sub.name)) return '';
      var next = sub.now ?? '';
      if (next.isEmpty || next == sub.name) next = fastest(sub);
      if (next.isEmpty) return '';
      name = next;
    }
    return name;
  }

  /// 给「成员是组」的行生成「香港 · HK集群」这样的当前节点描述
  String? _groupNodeText(List<Group> groups, Proxy proxy, String testUrl) {
    final sub = groups.getGroup(proxy.name);
    if (sub == null) return null;
    final name = _resolvedName(groups, sub, testUrl);
    if (name.isEmpty || name == proxy.name) return null;
    return _withRegionLabel(context, name);
  }

  void _selectNode(Group group, Proxy proxy) {
    final canSelect =
        group.type == GroupType.Selector || group.type.isComputedSelected;
    if (!canSelect) {
      globalState.showNotifier(
        context.xb('该分组由策略自动决定，不能手动切换', 'This group is automatic'),
      );
      return;
    }
    final current = ref.read(getProxyNameProvider(group.name)) ?? '';
    final next = group.type.isComputedSelected
        ? (current == proxy.name ? '' : proxy.name)
        : proxy.name;
    // 先给本地即时反馈：换节点时不让界面等核心回包
    setState(() => _localSelected[group.name] = next);
    // 换节点不要 600ms 防抖：点完立刻让核心切换
    globalState.appController.changeProxyDebounce(
      group.name,
      next,
      duration: Duration.zero,
    );
    // 选中记忆延后写库：setProfile 会触发整棵树重建，挡住点击手感
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      globalState.appController.updateCurrentSelectedMap(group.name, next);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider);
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    // 规则模式不含 GLOBAL，全局模式才含（与原生 currentGroupsState 一致）
    final groups = ref.watch(currentGroupsStateProvider).value;
    final profile = ref.watch(currentProfileProvider);
    final activeName = profile?.currentGroupName ?? '';

    if (!_expandedInit && groups.isNotEmpty) {
      _expandedInit = true;
      _expanded = groups.getGroup(activeName)?.name ?? groups.first.name;
    }

    final realNodesOf = <String, List<Proxy>>{
      for (final g in groups) g.name: g.all.where(_isRealProxy).toList(),
    };
    final testList = <Proxy>[
      for (final list in realNodesOf.values) ...list,
    ];
    final testUrl = ref.watch(appSettingProvider).testUrl;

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
                _PillButton(
                  icon: Icons.refresh_rounded,
                  label: context.xb('刷新订阅', 'Refresh'),
                  onTap: _refresh,
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => _testAll(testList),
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
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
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
            child: groups.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      child: Text(
                        mode == Mode.direct
                            ? context.xb(
                                '当前是直连模式，没有可用节点',
                                'Direct mode, no servers',
                              )
                            : context.xb(
                                '暂无节点，先刷新订阅',
                                'No servers yet, refresh the subscription',
                              ),
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(fontSize: 12.5, color: XbColors.textSub),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                    itemCount: groups.length,
                    itemBuilder: (context, index) {
                      final group = groups[index];
                      final nodes = realNodesOf[group.name] ?? const <Proxy>[];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RepaintBoundary(
                            child: _GroupCard(
                              group: group,
                              isActive: group.name == activeName,
                              count: nodes.length,
                              selectedName:
                                  _localSelected[group.name] ?? group.now ?? '',
                              delayName: _resolvedName(groups, group, testUrl),
                              testUrl: testUrl,
                              tested: _tested,
                              expanded: _expanded == group.name,
                              onTap: () => setState(() {
                                _expanded =
                                    _expanded == group.name ? null : group.name;
                              }),
                            ),
                          ),
                          if (_expanded == group.name)
                            for (final node in nodes)
                              Padding(
                                padding:
                                    const EdgeInsets.only(left: 14, top: 8),
                                child: RepaintBoundary(
                                  child: _NodeCard(
                                    proxy: node,
                                    groupNodeText:
                                        _groupNodeText(groups, node, testUrl),
                                    selected: (_localSelected[group.name] ??
                                            group.now) ==
                                        node.name,
                                    testUrl: testUrl,
                                    tested: _tested,
                                    testing: _testingNames.contains(node.name),
                                    onTestDelay: () => _testOne(node),
                                    onTap: () => _selectNode(group, node),
                                  ),
                                ),
                              ),
                          const SizedBox(height: 10),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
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

/// 胶囊按钮（刷新订阅）
class _PillButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final Future<void> Function() onTap;

  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  State<_PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<_PillButton> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _loading
          ? null
          : () async {
              setState(() => _loading = true);
              try {
                await widget.onTap();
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
                : Icon(widget.icon, size: 15, color: XbColors.textSub),
            const SizedBox(width: 6),
            Text(widget.label,
                style: TextStyle(fontSize: 12.5, color: XbColors.text)),
          ],
        ),
      ),
    );
  }
}

/// 分组卡
class _GroupCard extends ConsumerWidget {
  final Group group;
  final bool isActive;
  final int count;
  final String selectedName;

  /// 解析到真节点后的名字，延迟按它取（与首页服务器卡口径一致）
  final String delayName;
  final String testUrl;
  final Map<String, int> tested;
  final bool expanded;
  final VoidCallback onTap;

  const _GroupCard({
    required this.group,
    required this.isActive,
    required this.count,
    required this.selectedName,
    required this.delayName,
    required this.testUrl,
    required this.tested,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = delayName.isEmpty
        ? null
        : (tested.containsKey(delayName)
            ? tested[delayName]
            : ref.watch(
                getDelayProvider(proxyName: delayName, testUrl: testUrl)));
    final title = switch (group.type) {
      GroupType.URLTest => context.xb('自动选择', 'Auto Select'),
      GroupType.LoadBalance => context.xb('负载均衡', 'Load Balance'),
      GroupType.Fallback => context.xb('故障转移', 'Fallback'),
      GroupType.Relay => context.xb('链式代理', 'Relay'),
      GroupType.Selector => group.name,
    };
    // 自动类组：优先显示当前真正生效的节点，没解析出来才退回说明文案
    final activeNodeText = delayName.isEmpty || delayName == group.name
        ? null
        : _withRegionLabel(context, delayName);
    final subtitle = switch (group.type) {
      GroupType.URLTest ||
      GroupType.LoadBalance ||
      GroupType.Fallback ||
      GroupType.Relay =>
        activeNodeText ??
            switch (group.type) {
              GroupType.URLTest => context.xb(
                  '自动连接延迟最低的节点',
                  'Connects to the fastest server',
                ),
              GroupType.LoadBalance => context.xb(
                  '流量分散到多个节点，更稳定',
                  'Spreads traffic across servers',
                ),
              GroupType.Fallback => context.xb('按顺序故障转移', 'Failover in order'),
              _ => context.xb('链式转发', 'Chain forwarding'),
            },
      GroupType.Selector => selectedName.isEmpty
          ? context.xb('手动选择', 'Select manually')
          : selectedName,
    };
    final fg = isActive ? Colors.white : XbColors.text;
    final sub =
        isActive ? Colors.white.withValues(alpha: 0.78) : XbColors.textSub;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        decoration: BoxDecoration(
          gradient: isActive ? XbColors.brandGradient : null,
          color: isActive ? null : XbColors.cardFill,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isActive ? Colors.transparent : XbColors.outline,
          ),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: sub),
                  ),
                ],
              ),
            ),
            if (delay != null)
              _DelayChip(
                delay: xbFakeDelay(delay, delayName),
                onGradient: isActive,
              ),
            const SizedBox(width: 6),
            Text('$count', style: TextStyle(fontSize: 11.5, color: sub)),
            Icon(
              expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: sub,
            ),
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
  final bool testing;
  final VoidCallback onTestDelay;
  final VoidCallback onTap;

  /// 成员本身是一个组（自动选择 / 故障转移）时，用它当前生效的节点做副标题
  final String? groupNodeText;

  const _NodeCard({
    required this.proxy,
    required this.selected,
    required this.testUrl,
    required this.tested,
    required this.testing,
    required this.onTestDelay,
    required this.onTap,
    this.groupNodeText,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final region = XbRegion.of(proxy.name);
    final delay = tested.containsKey(proxy.name)
        ? tested[proxy.name]
        : ref.watch(getDelayProvider(proxyName: proxy.name, testUrl: testUrl));

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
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
                    groupNodeText ??
                        '${proxy.type.toUpperCase()} ${context.xb('协议', 'protocol')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: XbColors.textSub),
                  ),
                ],
              ),
            ),
            if (delay != null)
              _DelayChip(
                delay: xbFakeDelay(delay, proxy.name),
                onGradient: false,
                testing: testing,
                onTap: onTestDelay,
              )
            else
              _DelayChip(
                delay: -1,
                onGradient: false,
                label: context.xb('测速', 'Test'),
                testing: testing,
                onTap: onTestDelay,
              ),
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

/// 延迟胶囊（点一下单条测速）
class _DelayChip extends StatelessWidget {
  final int delay;
  final bool onGradient;
  final bool testing;
  final String? label;
  final VoidCallback? onTap;

  const _DelayChip({
    required this.delay,
    required this.onGradient,
    this.testing = false,
    this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ok = delay > 0;
    final color = !ok
        ? XbColors.danger
        : (delay < 150
            ? XbColors.ok
            : (delay < 300 ? const Color(0xFFF5B23E) : XbColors.danger));
    final base = onGradient ? Colors.white : color;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: base.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (testing)
            SizedBox(
              width: 11,
              height: 11,
              child: CircularProgressIndicator(strokeWidth: 1.6, color: base),
            )
          else
            Icon(
              onTap == null
                  ? Icons.network_ping_rounded
                  : Icons.refresh_rounded,
              size: 12,
              color: base,
            ),
          const SizedBox(width: 4),
          Text(
            testing
                ? context.xb('测速中', 'Testing')
                : (label ?? (ok ? '$delay ms' : context.xb('超时', 'Timeout'))),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: base,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: testing ? null : onTap,
      child: chip,
    );
  }
}
