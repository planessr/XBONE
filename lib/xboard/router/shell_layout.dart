import 'dart:io';
import 'package:fl_clash/xboard/widgets/navigation/desktop_navigation_rail.dart';
import 'package:fl_clash/xboard/widgets/navigation/mobile_navigation_bar.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 适配性 Shell 布局
/// 桌面端：左侧图标栏 + 内容区
/// 移动端：底部胶囊导航 + 内容区
/// 两端统一 4 个入口：首页 / 节点 / 商店 / 我的
class AdaptiveShellLayout extends ConsumerWidget {
  final StatefulNavigationShell child;

  const AdaptiveShellLayout({
    super.key,
    required this.child,
  });

  static const _paths = ['/', '/servers', '/plans', '/me'];

  void _onDestinationSelected(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/');
        break;
      case 1:
        context.go('/servers');
        break;
      case 2:
        context.go('/plans');
        break;
      case 3:
        context.go('/me');
        break;
    }
  }

  int _getCurrentIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    if (location == '/') return 0;
    if (location.startsWith('/servers')) return 1;
    if (location.startsWith('/plans')) return 2;
    if (location.startsWith('/me')) return 3;
    return -1;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDesktop =
        Platform.isLinux || Platform.isWindows || Platform.isMacOS;
    final currentIndex = _getCurrentIndex(context);

    if (isDesktop) {
      return Row(
        children: [
          DesktopNavigationRail(
            selectedIndex: currentIndex,
            onDestinationSelected: (index) =>
                _onDestinationSelected(context, index),
          ),
          Expanded(
            child: Container(
              color: XbColors.bg,
              child: child,
            ),
          ),
        ],
      );
    }

    // 移动端底栏只有 3 个入口：首页 / 商店 / 我的（节点从首页节点条进入）
    const barToBranch = [0, 2, 4];
    final barIndex = barToBranch.indexOf(currentIndex);

    return Scaffold(
      backgroundColor: XbColors.bg,
      body: child,
      bottomNavigationBar: MobileNavigationBar(
        selectedIndex: barIndex,
        onDestinationSelected: (index) {
          final branch = barToBranch[index.clamp(0, barToBranch.length - 1)];
          // 直接切分支（保留各分支页面状态）；重复点当前分支时回到该分支首页。
          child.goBranch(branch, initialLocation: branch == child.currentIndex);
        },
      ),
    );
  }
}
