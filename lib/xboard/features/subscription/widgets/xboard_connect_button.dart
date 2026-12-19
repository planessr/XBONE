import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';

/// 启动代理横条（按定稿）：整条为按钮
/// 未启动：蓝紫渐变，标题「启动代理」+ 副标题「自动选择延迟最低的节点」
/// 启动后：整条转绿，标题「停止代理」+ 副标题「运行时长 00:12:34 · 已加密传输」
class XBoardConnectButton extends ConsumerStatefulWidget {
  final bool isFloating; // 兼容旧参数，横条模式忽略
  const XBoardConnectButton({
    super.key,
    this.isFloating = false,
  });
  @override
  ConsumerState<XBoardConnectButton> createState() =>
      _XBoardConnectButtonState();
}

class _XBoardConnectButtonState extends ConsumerState<XBoardConnectButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool isStart = false;

  @override
  void initState() {
    super.initState();
    isStart = globalState.appState.runTime != null;
    _controller = AnimationController(
      vsync: this,
      value: isStart ? 1 : 0,
      duration: const Duration(milliseconds: 220),
    );
    ref.listenManual(
      runTimeProvider.select((state) => state != null),
      (prev, next) {
        if (next != isStart) {
          isStart = next;
          updateController();
        }
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  handleSwitchStart() {
    isStart = !isStart;
    updateController();
    debouncer.call(
      FunctionTag.updateStatus,
      () {
        globalState.appController.updateStatus(isStart);
      },
      duration: commonDuration,
    );
  }

  updateController() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isStart) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    final state = ref.watch(startButtonSelectorStateProvider);
    // 配置没被内核加载出节点时，启动会直接崩：先卡住，提示去刷新
    final hasProxies = ref.watch(groupsProvider.select((s) => s.isNotEmpty));
    final enabled = state.isInit && state.hasProfile && hasProxies;
    return _buildBar(
        enabled: enabled, noProxies: state.hasProfile && !hasProxies);
  }

  Widget _buildBar({required bool enabled, bool noProxies = false}) {
    return Consumer(
      builder: (_, ref, __) {
        final runTime = ref.watch(runTimeProvider);
        final connected = enabled && isStart && runTime != null;

        final List<Color> colors;
        final Color glow;
        if (!enabled) {
          colors = const [Color(0xFF2C3358), Color(0xFF23294A)];
          glow = XbColors.brand;
        } else if (connected) {
          colors = const [Color(0xFF2BD07C), Color(0xFF12A05C)];
          glow = const Color(0xFF22C55E);
        } else {
          colors = const [Color(0xFF5B6BEE), Color(0xFF4A3FC8)];
          glow = XbColors.brandSoft;
        }

        final title = !enabled
            ? context.xb('启动代理', 'Start proxy')
            : (connected
                ? context.xb('停止代理', 'Stop proxy')
                : context.xb('启动代理', 'Start proxy'));
        final subtitle = noProxies
            ? context.xb('节点未就绪，去「节点」页刷新订阅',
                'No servers ready, refresh on the Servers page')
            : !enabled
                ? context.xb('暂无订阅，请先登录', 'No subscription, sign in first')
                : (connected
                    ? '${context.xb('运行时长', 'Uptime')} ${utils.getTimeText(runTime)} · ${context.xb('已加密传输', 'Encrypted')}'
                    : context.xb(
                        '自动选择延迟最低的节点', 'Auto-pick the lowest latency server'));

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? handleSwitchStart : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
            height: 74,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color: glow.withValues(alpha: 0.28),
                        blurRadius: 26,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Icon(
                    connected ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 26,
                    color: enabled
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                          color: enabled
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.62),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.2,
                          color: Colors.white.withValues(
                            alpha: enabled ? 0.80 : 0.50,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
