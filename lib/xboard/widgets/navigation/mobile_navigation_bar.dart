import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'package:flutter/material.dart';

/// 移动端底部导航栏（定稿样式：深藏青胶囊 + 4 个入口）
class MobileNavigationBar extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onDestinationSelected;

  const MobileNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    return XbBottomBar(
      selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
      onSelected: onDestinationSelected,
    );
  }
}
