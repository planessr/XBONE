import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:fl_clash/xboard/services/services.dart';
import 'package:fl_clash/xboard/core/core.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'tun_introduction_dialog.dart';
import 'package:fl_clash/l10n/l10n.dart';

// 初始化文件级日志器
final _logger = FileLogger('xboard_outbound_mode.dart');

class XBoardOutboundMode extends StatelessWidget {
  const XBoardOutboundMode({super.key});
  void _handleModeChange(WidgetRef ref, Mode modeOption) {
    _logger.debug('[XBoardOutboundMode] 切换模式到: $modeOption');
    globalState.appController.changeMode(modeOption);
    if (modeOption == Mode.global) {
      _logger.debug('[XBoardOutboundMode] 切换到全局模式，执行自动节点选择');
      Future.delayed(const Duration(milliseconds: 100), () {
        _selectValidProxyForGlobalMode(ref);
      });
    }
  }

  Future<void> _handleTunToggle(
      BuildContext context, WidgetRef ref, bool selected) async {
    if (selected) {
      final storageService = ref.read(storageServiceProvider);
      final hasShownResult = await storageService.hasTunFirstUseShown();
      final hasShown = hasShownResult.dataOrNull ?? false;
      if (!hasShown) {
        if (context.mounted) {
          final shouldEnable = await TunIntroductionDialog.show(context);
          if (shouldEnable == true) {
            await storageService.markTunFirstUseShown();
            ref.read(patchClashConfigProvider.notifier).updateState(
                  (state) => state.copyWith.tun(enable: true),
                );
          }
        }
      } else {
        ref.read(patchClashConfigProvider.notifier).updateState(
              (state) => state.copyWith.tun(enable: true),
            );
      }
    } else {
      ref.read(patchClashConfigProvider.notifier).updateState(
            (state) => state.copyWith.tun(enable: false),
          );
    }
  }

  void _selectValidProxyForGlobalMode(WidgetRef ref) {
    _logger.debug('[XBoardOutboundMode] 开始选择有效代理节点');
    final groups = ref.read(groupsProvider);
    if (groups.isEmpty) {
      _logger.debug('[XBoardOutboundMode] 没有可用的代理组');
      return;
    }
    final globalGroup = groups.firstWhere(
      (group) => group.name == GroupName.GLOBAL.name,
      orElse: () => groups.first,
    );
    _logger.debug(
        '[XBoardOutboundMode] 找到全局组: ${globalGroup.name}, 节点数: ${globalGroup.all.length}');
    if (globalGroup.all.isEmpty) {
      _logger.debug('[XBoardOutboundMode] 全局组没有可用节点');
      return;
    }
    Proxy? validProxy;
    for (final proxy in globalGroup.all) {
      _logger.debug('[XBoardOutboundMode] 检查节点: ${proxy.name}');
      if (proxy.name.toUpperCase() != 'DIRECT' &&
          proxy.name.toLowerCase() != 'direct' &&
          proxy.name.toUpperCase() != 'REJECT') {
        validProxy = proxy;
        _logger.debug('[XBoardOutboundMode] 选择有效代理节点: ${proxy.name}');
        break;
      }
    }
    if (validProxy != null) {
      _logger.debug('[XBoardOutboundMode] 设置选中代理: ${validProxy.name}');
      globalState.appController.updateCurrentSelectedMap(
        globalGroup.name,
        validProxy.name,
      );
      _logger.debug('[XBoardOutboundMode] 代理节点设置完成');
    } else {
      _logger.debug('[XBoardOutboundMode] 没有找到有效的代理节点');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final mode =
            ref.watch(patchClashConfigProvider.select((state) => state.mode));
        final tunEnabled = ref.watch(
            patchClashConfigProvider.select((state) => state.tun.enable));
        return XbCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.tune_rounded, color: XbColors.textSub, size: 16),
                  const SizedBox(width: 6),
                  Text(context.xb('代理模式', 'Proxy mode'),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: XbColors.text)),
                  const Spacer(),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _handleTunToggle(context, ref, !tunEnabled),
                    child: Row(
                      children: [
                        Text(
                          'TUN',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                tunEnabled ? FontWeight.w700 : FontWeight.w500,
                            color: tunEnabled ? XbColors.ok : XbColors.textSub,
                          ),
                        ),
                        const SizedBox(width: 7),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                          width: 40,
                          height: 23,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: tunEnabled
                                ? XbColors.ok
                                : (XbColors.isLight
                                    ? const Color(0xFFDDE3F0)
                                    : const Color(0xFF2A3150)),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: tunEnabled
                                  ? XbColors.ok
                                  : Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                            alignment: tunEnabled
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              width: 17,
                              height: 17,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  children: [
                    _segItem(
                      label: context.xb('规则', 'Rule'),
                      selected: mode == Mode.rule,
                      onTap: () => _handleModeChange(ref, Mode.rule),
                    ),
                    _segItem(
                      label: context.xb('全局', 'Global'),
                      selected: mode == Mode.global,
                      onTap: () => _handleModeChange(ref, Mode.global),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _getModeDescription(mode, tunEnabled, context),
                style: TextStyle(
                    fontSize: 11, color: XbColors.textDim, height: 1.5),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _segItem({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Color? selectedColor,
  }) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 36,
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      selectedColor ?? XbColors.brand,
                      (selectedColor ?? XbColors.brand).withValues(alpha: 0.72)
                    ],
                  )
                : null,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? Colors.white : XbColors.textSub,
            ),
          ),
        ),
      ),
    );
  }

  String _getModeDescription(Mode mode, bool tunEnabled, BuildContext context) {
    final tunStatus = tunEnabled ? ' · ${context.xb('TUN 已开启', 'TUN on')}' : '';
    switch (mode) {
      case Mode.rule:
        return '${context.xb('按规则自动选择直连或代理', 'Route by rules, direct or proxied')}$tunStatus';
      case Mode.global:
        return '${context.xb('所有流量经由代理节点', 'All traffic through the server')}$tunStatus';
      case Mode.direct:
        return '${context.xb('所有流量直连，不经过代理', 'All traffic direct, no proxy')}$tunStatus';
    }
  }
}
