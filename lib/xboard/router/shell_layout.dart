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

  /// 按路径解析出对应的分支下标（与 routes.dart 里 branches 顺序一致）
  static int _branchOf(String location) {
    if (location.startsWith('/servers')) return 1;
    if (location.startsWith('/plans')) return 2;
    if (location.startsWith('/support')) return 3;
    if (location.startsWith('/me') ||
        location.startsWith('/account') ||
        location.startsWith('/orders') ||
        location.startsWith('/traffic') ||
        location.startsWith('/invite') ||
        location.startsWith('/ticket') ||
        location.startsWith('/feedback')) {
      return 4;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    final isDesktop =
        Platform.isLinux || Platform.isWindows || Platform.isMacOS;
    // 桌面端窗口按手机尺寸运行：窄窗口走手机布局（底部导航），宽窗口才用侧边栏
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final currentIndex = _getCurrentIndex(context);

    if (isDesktop && isWide) {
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
    final barIndex = barToBranch.indexOf(
      _branchOf(GoRouterState.of(context).uri.path),
    );

    return Scaffold(
      backgroundColor: XbColors.bg,
      extendBody: true,
      body: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: child,
      ),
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
