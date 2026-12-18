import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/proxies/proxies.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 节点页：节点列表即「切换代理」列表（ProxiesView），工具菜单内含网络检测 / 解锁检测
class XbServersPage extends StatelessWidget {
  const XbServersPage({super.key});

  @override
  Widget build(BuildContext context) {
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
                    } else {
                      context.push('/servers/unlock-check');
                    }
                  },
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 10, 18, 6),
            child: Row(
              children: [_XbRefreshPill()],
            ),
          ),
          const Expanded(child: ProxiesView()),
        ],
      ),
    );
  }
}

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
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      onSelected: onSelected,
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'network',
          height: 62,
          child: _ToolItem(
            icon: Icons.network_check_rounded,
            color: XbColors.blue,
            title: context.xb('网络检测', 'Network Diagnostics'),
            subtitle: context.xb(
              '查出节点为什么连不上',
              "Find out why a server won't connect",
            ),
          ),
        ),
        PopupMenuItem<String>(
          value: 'unlock',
          height: 62,
          child: _ToolItem(
            icon: Icons.lock_outline_rounded,
            color: XbColors.brandSoft,
            title: context.xb('解锁检测', 'Unlock Check'),
            subtitle: context.xb(
              '哪些节点能用 ChatGPT、Netflix',
              'Servers for ChatGPT, Netflix',
            ),
          ),
        ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: XbDeco.pill(),
        child: Row(
          children: [
            const Icon(Icons.build_circle_outlined,
                size: 16, color: XbColors.text),
            const SizedBox(width: 6),
            Text(
              context.xb('工具', 'Tools'),
              style: const TextStyle(fontSize: 12.5, color: XbColors.text),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _ToolItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: XbColors.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: XbColors.textSub),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 手动更新订阅（不改动其它设置，全量拉取一次后刷新分组）
class _XbRefreshPill extends ConsumerStatefulWidget {
  const _XbRefreshPill();

  @override
  ConsumerState<_XbRefreshPill> createState() => _XbRefreshPillState();
}

class _XbRefreshPillState extends ConsumerState<_XbRefreshPill> {
  bool _busy = false;

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(xboardUserProvider.notifier).refreshSubscriptionInfo();
      await globalState.appController.updateGroups();
    } catch (_) {
      // 失败由订阅状态提示承载
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _busy ? null : _refresh,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: XbDeco.pill(),
        child: Row(
          children: [
            _busy
                ? const SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(XbColors.textSub),
                    ),
                  )
                : const Icon(Icons.refresh_rounded,
                    size: 15, color: XbColors.textSub),
            const SizedBox(width: 6),
            Text(
              _busy
                  ? context.xb('更新中', 'Updating')
                  : context.xb('刷新订阅', 'Refresh'),
              style: const TextStyle(fontSize: 12.5, color: XbColors.textSub),
            ),
          ],
        ),
      ),
    );
  }
}
