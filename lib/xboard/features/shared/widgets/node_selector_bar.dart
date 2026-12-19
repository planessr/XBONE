import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/proxies/proxies.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/features/latency/services/auto_latency_service.dart';
import 'package:fl_clash/xboard/features/latency/widgets/latency_indicator.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

class NodeSelectorBar extends ConsumerStatefulWidget {
  const NodeSelectorBar({super.key});
  @override
  ConsumerState<NodeSelectorBar> createState() => _NodeSelectorBarState();
}

class _NodeSelectorBarState extends ConsumerState<NodeSelectorBar> {
  String? _lastProxyName;
  bool _isFirstBuild = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      autoLatencyService.initialize(ref);
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) {
          autoLatencyService.testCurrentNode();
        }
      });
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    final groups = ref.watch(groupsProvider);
    final selectedMap = ref.watch(selectedMapProvider);
    final mode =
        ref.watch(patchClashConfigProvider.select((state) => state.mode));
    ref.listen(runTimeProvider, (previous, next) {
      final wasConnected = previous != null;
      final isConnected = next != null;
      if (wasConnected != isConnected) {
        autoLatencyService.onConnectionStatusChanged(isConnected);
      }
    });
    ref.listen(selectedMapProvider, (previous, next) {
      if (previous != null && next != previous) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            autoLatencyService.onNodeChanged();
          }
        });
      }
    });
    if (groups.isEmpty) {
      return _buildEmptyState(context);
    }
    Group? currentGroup;
    Proxy? currentProxy;
    if (mode == Mode.global) {
      currentGroup = groups.firstWhere(
        (group) => group.name == GroupName.GLOBAL.name,
        orElse: () => groups.first,
      );
    } else if (mode == Mode.rule) {
      for (final group in groups) {
        if (group.hidden == true) continue;
        if (group.name == GroupName.GLOBAL.name) continue;
        final selectedProxyName = selectedMap[group.name];
        if (selectedProxyName != null && selectedProxyName.isNotEmpty) {
          final referencedGroup = groups.firstWhere(
            (g) => g.name == selectedProxyName,
            orElse: () => group, // 如果没找到引用的组，就使用当前组
          );
          if (referencedGroup.name == selectedProxyName &&
              referencedGroup.type == GroupType.URLTest) {
            currentGroup = referencedGroup;
            break;
          } else {
            currentGroup = group;
            break;
          }
        }
      }
      if (currentGroup == null) {
        currentGroup = groups.firstWhere(
          (group) =>
              group.hidden != true && group.name != GroupName.GLOBAL.name,
          orElse: () => groups.first,
        );
        if (currentGroup.now != null && currentGroup.now!.isNotEmpty) {
          final nowValue = currentGroup.now!;
          final referencedGroup = groups.firstWhere(
            (g) => g.name == nowValue,
            orElse: () => currentGroup!,
          );
          if (referencedGroup.name == nowValue &&
              referencedGroup.type == GroupType.URLTest) {
            currentGroup = referencedGroup;
          }
        }
      }
    }
    if (currentGroup == null || currentGroup.all.isEmpty) {
      return _buildEmptyState(context);
    }
    final selectedProxyName = selectedMap[currentGroup.name] ?? "";
    String realNodeName;
    if (currentGroup.type == GroupType.URLTest) {
      realNodeName = currentGroup.now ?? "";
    } else {
      realNodeName = currentGroup.getCurrentSelectedName(selectedProxyName);
    }
    if (realNodeName.isNotEmpty) {
      currentProxy = currentGroup.all.firstWhere(
        (proxy) => proxy.name == realNodeName,
        orElse: () => currentGroup!.all.first,
      );
    } else {
      currentProxy = currentGroup.all.first;
    }
    _checkNodeChange(currentProxy);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: _buildProxyDisplay(context, currentGroup, currentProxy),
    );
  }

  Widget _buildProxyDisplay(BuildContext context, Group group, Proxy proxy) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: XbCard(
        padding: EdgeInsets.zero,
        onTap: _openProxies,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: XbDeco.icon(
                    const Color(0xFF8C93FF), const Color(0xFF5B4BD6)),
                child: const Icon(Icons.public_rounded,
                    size: 19, color: Colors.white),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      proxy.name,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: XbColors.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(group.name,
                            style: TextStyle(
                                fontSize: 10.5, color: XbColors.textDim)),
                        const SizedBox(width: 8),
                        _buildProxyLatency(proxy),
                      ],
                    ),
                  ],
                ),
              ),
              _switchPill(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _switchPill() {
    return GestureDetector(
      onTap: _openProxies,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: XbColors.brand.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: XbColors.brand.withValues(alpha: 0.35)),
        ),
        alignment: Alignment.center,
        child: Text(context.xb('切换', 'Switch'),
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF9FA8FF))),
      ),
    );
  }

  void _openProxies() {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CommonScaffold(
          title: AppLocalizations.of(context).xboardProxy,
          body: const ProxiesView(),
        ),
      ),
    );
  }

  Widget _buildProxyLatency(Proxy proxy) {
    final delayState = ref.watch(getDelayProvider(
      proxyName: proxy.name,
      testUrl: ref.read(appSettingProvider).testUrl,
    ));
    return LatencyIndicator(
      delayValue: delayState,
      onTap: () => _handleManualTest(proxy),
      showIcon: true,
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: XbCard(
        padding: EdgeInsets.zero,
        onTap: _openProxies,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: XbDeco.icon(
                    const Color(0xFFFFB020), const Color(0xFFF97316)),
                child: const Icon(Icons.wifi_off_rounded,
                    size: 19, color: Colors.white),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.xb('暂无可用节点', 'No servers yet'),
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: XbColors.text)),
                    SizedBox(height: 4),
                    Text(context.xb('点击前往节点页选择', 'Tap to pick on Servers'),
                        style:
                            TextStyle(fontSize: 10.5, color: XbColors.textDim)),
                  ],
                ),
              ),
              _switchPill(),
            ],
          ),
        ),
      ),
    );
  }

  void _checkNodeChange(Proxy currentProxy) {
    if (_isFirstBuild) {
      _lastProxyName = currentProxy.name;
      _isFirstBuild = false;
      return;
    }
    if (_lastProxyName != currentProxy.name) {
      _lastProxyName = currentProxy.name;
      autoLatencyService.onNodeChanged();
    }
  }

  void _handleManualTest(Proxy proxy) {
    autoLatencyService.testProxy(proxy, forceTest: true);
  }
}
