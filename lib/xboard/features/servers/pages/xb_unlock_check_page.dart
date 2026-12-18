import 'dart:async';

import 'package:fl_clash/clash/clash.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_region.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class _XbService {
  final String id;
  final String zh;
  final String en;
  final String url;
  final bool ai;

  const _XbService({
    required this.id,
    required this.zh,
    required this.en,
    required this.url,
    required this.ai,
  });
}

/// 解锁检测：选中节点 → 点服务 → 逐节点探测该服务接口可达性
class XbUnlockCheckPage extends ConsumerStatefulWidget {
  const XbUnlockCheckPage({super.key});

  @override
  ConsumerState<XbUnlockCheckPage> createState() => _XbUnlockCheckPageState();
}

class _XbUnlockCheckPageState extends ConsumerState<XbUnlockCheckPage> {
  static const _maxSelect = 30;

  static const _services = <_XbService>[
    _XbService(
      id: 'chatgpt',
      zh: 'ChatGPT',
      en: 'ChatGPT',
      url: 'https://chatgpt.com/cdn-cgi/trace',
      ai: true,
    ),
    _XbService(
      id: 'claude',
      zh: 'Claude',
      en: 'Claude',
      url: 'https://claude.ai/cdn-cgi/trace',
      ai: true,
    ),
    _XbService(
      id: 'gemini',
      zh: 'Gemini',
      en: 'Gemini',
      url: 'https://gemini.google.com/',
      ai: true,
    ),
    _XbService(
      id: 'antigravity',
      zh: 'Antigravity',
      en: 'Antigravity',
      url: 'https://antigravity.google/',
      ai: true,
    ),
    _XbService(
      id: 'copilot',
      zh: 'Copilot',
      en: 'Copilot',
      url: 'https://copilot.microsoft.com/',
      ai: true,
    ),
    _XbService(
      id: 'grok',
      zh: 'Grok',
      en: 'Grok',
      url: 'https://grok.com/',
      ai: true,
    ),
    _XbService(
      id: 'netflix',
      zh: 'Netflix',
      en: 'Netflix',
      url: 'https://www.netflix.com/title/81280792',
      ai: false,
    ),
    _XbService(
      id: 'disney',
      zh: 'Disney+',
      en: 'Disney+',
      url: 'https://www.disneyplus.com/',
      ai: false,
    ),
    _XbService(
      id: 'youtube',
      zh: 'YouTube 会员',
      en: 'YouTube Premium',
      url: 'https://www.youtube.com/premium',
      ai: false,
    ),
    _XbService(
      id: 'tiktok',
      zh: 'TikTok',
      en: 'TikTok',
      url: 'https://www.tiktok.com/',
      ai: false,
    ),
    _XbService(
      id: 'spotify',
      zh: 'Spotify',
      en: 'Spotify',
      url: 'https://open.spotify.com/',
      ai: false,
    ),
    _XbService(
      id: 'prime',
      zh: 'Prime Video',
      en: 'Prime Video',
      url: 'https://www.primevideo.com/',
      ai: false,
    ),
    _XbService(
      id: 'hbo',
      zh: 'HBO Max',
      en: 'HBO Max',
      url: 'https://www.max.com/',
      ai: false,
    ),
    _XbService(
      id: 'bilibili',
      zh: 'B站港澳台',
      en: 'Bilibili HK/TW',
      url: 'https://www.bilibili.com/bangumi/',
      ai: false,
    ),
  ];

  static const _groupLikeTypes = {
    'Selector',
    'URLTest',
    'Fallback',
    'LoadBalance',
    'Relay',
    'Direct',
    'Reject',
    'RejectDrop',
    'Pass',
    'Compatible',
  };

  final Set<String> _selected = {};
  final Map<String, Map<String, int?>> _results = {};
  String? _runningService;
  String? _expandedService;

  List<String> get _allNodes {
    final groups = ref.read(groupsProvider);
    Group? group;
    for (final item in groups) {
      if (item.type == GroupType.Selector) {
        group = item;
        break;
      }
    }
    group ??= groups.isEmpty ? null : groups.first;
    if (group == null) return const [];
    return group.all
        .where((proxy) => !_groupLikeTypes.contains(proxy.type))
        .map((proxy) => proxy.name)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nodes = _allNodes;
      setState(() {
        _selected.addAll(nodes.take(10));
      });
    });
  }

  Future<void> _pickNodes() async {
    final nodes = _allNodes;
    final picked = <String>{..._selected};
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      backgroundColor: XbColors.bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.72,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 10, 6),
                      child: Row(
                        children: [
                          Text(
                            context.xb('选择节点', 'Select servers'),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: XbColors.text,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${picked.length}/$_maxSelect',
                            style: const TextStyle(
                              fontSize: 12,
                              color: XbColors.textSub,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(picked),
                            child: Text(context.xb('完成', 'Done')),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        itemCount: nodes.length,
                        itemBuilder: (context, index) {
                          final name = nodes[index];
                          final region = XbRegion.of(name);
                          final checked = picked.contains(name);
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              setSheetState(() {
                                if (checked) {
                                  picked.remove(name);
                                } else if (picked.length < _maxSelect) {
                                  picked.add(name);
                                }
                              });
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 11),
                              decoration: XbDeco.card(
                                color: XbColors.card.withValues(
                                  alpha: checked ? 0.92 : 0.6,
                                ),
                                border: checked
                                    ? XbColors.brandSoft.withValues(alpha: 0.5)
                                    : null,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    checked
                                        ? Icons.check_circle_rounded
                                        : Icons.circle_outlined,
                                    size: 18,
                                    color: checked
                                        ? XbColors.ok
                                        : XbColors.textDim,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(region.flag,
                                      style: const TextStyle(fontSize: 15)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: XbColors.text,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (result != null && mounted) {
      setState(() {
        _selected
          ..clear()
          ..addAll(result);
      });
    }
  }

  Future<void> _runService(_XbService service) async {
    if (_runningService != null) return;
    final nodes =
        _selected.isEmpty ? _allNodes.take(10).toList() : _selected.toList();
    if (nodes.isEmpty) return;
    setState(() {
      _runningService = service.id;
      _expandedService = service.id;
      _results[service.id] = {
        for (final node in nodes) node: null,
      };
    });

    final tasks = nodes.map((node) async {
      int? value;
      try {
        final delay = await clashCore
            .getDelay(service.url, node)
            .timeout(const Duration(seconds: 8));
        value = delay.value;
      } catch (_) {
        value = -1;
      }
      if (!mounted) return;
      setState(() {
        _results[service.id]![node] = value;
      });
    });
    await Future.wait(tasks);
    if (!mounted) return;
    setState(() => _runningService = null);
  }

  List<MapEntry<String, int?>> _rowsOf(_XbService service) {
    final data = _results[service.id];
    if (data == null) return const [];
    return data.entries.toList();
  }

  String _summaryOf(_XbService service) {
    final data = _results[service.id];
    if (data == null) return '';
    final okRegions = <String>[];
    for (final entry in data.entries) {
      final value = entry.value;
      if (value == null || value <= 0) continue;
      final label = XbRegion.of(entry.key).label;
      final name = label.isEmpty ? entry.key : label;
      if (!okRegions.contains(name)) okRegions.add(name);
    }
    return okRegions.join('、');
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(groupsProvider);
    final nodes = _allNodes;
    final aiServices = _services.where((s) => s.ai).toList();
    final mediaServices = _services.where((s) => !s.ai).toList();

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('解锁检测', 'Unlock Check')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbNotice(
                  text: context.xb(
                    '先选择要检测的节点（一次最多选 30 个），再点击下方服务即可检测。',
                    'Pick servers first (up to 30), then tap a service to test it.',
                  ),
                  icon: Icons.lightbulb_outline_rounded,
                ),
                const SizedBox(height: 16),
                XbSectionTitle(context.xb('检测节点', 'Servers to test')),
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _pickNodes,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 13),
                    decoration: XbDeco.card(),
                    child: Row(
                      children: [
                        const Icon(Icons.tune_rounded,
                            size: 17, color: XbColors.brandSoft),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${context.xb('已选', 'Selected')} ${_selected.length} / $_maxSelect '
                            '${context.xb('个节点', 'servers')}（${context.xb('共', 'total')} ${nodes.length} ${context.xb('个', '')}）',
                            style: const TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w600,
                              color: XbColors.text,
                            ),
                          ),
                        ),
                        Text(
                          context.xb('选择节点', 'Select'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: XbColors.brandSoft,
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            size: 18, color: XbColors.brandSoft),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                XbSectionTitle('AI ${context.xb('服务', 'services')}'),
                const SizedBox(height: 10),
                _ServiceGroup(
                  services: aiServices,
                  runningId: _runningService,
                  expandedId: _expandedService,
                  resultsOf: _results,
                  summaryOf: _summaryOf,
                  rowsOf: _rowsOf,
                  onTap: (service) {
                    if (_runningService == service.id) return;
                    if (_results.containsKey(service.id) &&
                        _expandedService == service.id) {
                      setState(() => _expandedService = null);
                      return;
                    }
                    _runService(service);
                  },
                ),
                const SizedBox(height: 18),
                XbSectionTitle(context.xb('影音', 'Streaming')),
                const SizedBox(height: 10),
                _ServiceGroup(
                  services: mediaServices,
                  runningId: _runningService,
                  expandedId: _expandedService,
                  resultsOf: _results,
                  summaryOf: _summaryOf,
                  rowsOf: _rowsOf,
                  onTap: (service) {
                    if (_runningService == service.id) return;
                    if (_results.containsKey(service.id) &&
                        _expandedService == service.id) {
                      setState(() => _expandedService = null);
                      return;
                    }
                    _runService(service);
                  },
                ),
                const SizedBox(height: 18),
                XbNotice(
                  text: context.xb(
                    '这里测的是节点地区与接口可达性。AI 服务还会看账号归属地和登录后风控，比如 Antigravity、Gemini 要求 Google 账号国家在支持范围内，且 Antigravity 登录后还会校验机房 IP 风控，检测通过不代表所有账号都可用。',
                    'This checks server region and endpoint reachability. AI services also depend on your account country and post-login risk control, so a pass does not guarantee every account works.',
                  ),
                  icon: Icons.info_outline_rounded,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceGroup extends StatelessWidget {
  final List<_XbService> services;
  final String? runningId;
  final String? expandedId;
  final Map<String, Map<String, int?>> resultsOf;
  final String Function(_XbService) summaryOf;
  final List<MapEntry<String, int?>> Function(_XbService) rowsOf;
  final ValueChanged<_XbService> onTap;

  const _ServiceGroup({
    required this.services,
    required this.runningId,
    required this.expandedId,
    required this.resultsOf,
    required this.summaryOf,
    required this.rowsOf,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: XbDeco.card(),
      child: Column(
        children: [
          for (var i = 0; i < services.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            _ServiceRow(
              service: services[i],
              running: runningId == services[i].id,
              expanded: expandedId == services[i].id,
              tested: resultsOf.containsKey(services[i].id),
              summary: summaryOf(services[i]),
              rows: rowsOf(services[i]),
              onTap: () => onTap(services[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  final _XbService service;
  final bool running;
  final bool expanded;
  final bool tested;
  final String summary;
  final List<MapEntry<String, int?>> rows;
  final VoidCallback onTap;

  const _ServiceRow({
    required this.service,
    required this.running,
    required this.expanded,
    required this.tested,
    required this.summary,
    required this.rows,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final okCount = rows.where((e) => (e.value ?? -1) > 0).length;
    final allDone = tested && rows.every((e) => e.value != null);
    final bool? passed = tested && allDone ? okCount > 0 : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              children: [
                if (running)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(XbColors.brandSoft),
                    ),
                  )
                else if (passed == true)
                  const Icon(Icons.check_circle_rounded,
                      size: 17, color: XbColors.ok)
                else if (passed == false)
                  const Icon(Icons.cancel_rounded,
                      size: 17, color: XbColors.danger)
                else
                  const Icon(Icons.circle_outlined,
                      size: 17, color: XbColors.textDim),
                const SizedBox(width: 10),
                Text(
                  context.xb(service.zh, service.en),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: XbColors.text,
                  ),
                ),
                const SizedBox(width: 10),
                if (tested && summary.isNotEmpty)
                  Expanded(
                    child: Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: XbColors.ok,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                if (!tested)
                  Text(
                    context.xb('点击检测', 'Tap to test'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: XbColors.textSub,
                    ),
                  )
                else
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: XbColors.textSub,
                  ),
              ],
            ),
          ),
        ),
        if (expanded && rows.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final entry in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, left: 27),
                    child: Row(
                      children: [
                        Text(
                          XbRegion.of(entry.key).flag,
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: XbColors.textSub,
                            ),
                          ),
                        ),
                        if (entry.value == null)
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.6,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  XbColors.textDim),
                            ),
                          )
                        else
                          Text(
                            entry.value! > 0
                                ? '${context.xb('能用', 'OK')} · ${entry.value} ms'
                                : context.xb('超时', 'Timeout'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: entry.value! > 0
                                  ? XbColors.ok
                                  : XbColors.danger,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
