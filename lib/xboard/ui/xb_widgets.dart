import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:flutter/material.dart';

/// 顶部品牌栏：仅 logo + 铃铛（按定稿要求，不显示机场名与套餐名）
class XbTopBar extends StatelessWidget {
  final VoidCallback? onBell;
  final bool hasNotice;
  final Widget? trailing;

  const XbTopBar({
    super.key,
    this.onBell,
    this.hasNotice = true,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: XbDeco.icon(XbColors.brandSoft, Color(0xFF5B4BD6), radius: 13),
            child: const Icon(Icons.shield_rounded, size: 21, color: Colors.white),
          ),
          const Spacer(),
          if (trailing != null) trailing!,
          if (trailing != null) const SizedBox(width: 10),
          GestureDetector(
            onTap: onBell,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: XbColors.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                  ),
                  child: const Icon(Icons.notifications_none_rounded,
                      size: 20, color: XbColors.text),
                ),
                if (hasNotice)
                  Positioned(
                    right: 11,
                    top: 10,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: XbColors.danger,
                        shape: BoxShape.circle,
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
}

/// 通用卡片
class XbCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? color;
  final Color? border;

  const XbCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 18,
    this.onTap,
    this.gradient,
    this.color,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: gradient != null
          ? BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: border ?? Colors.white.withValues(alpha: 0.08)),
            )
          : XbDeco.card(radius: radius, color: color, border: border),
      child: child,
    );
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: content);
  }
}

/// 方形渐变图标块
class XbIconBlock extends StatelessWidget {
  final IconData icon;
  final Color colorA;
  final Color colorB;
  final double size;

  const XbIconBlock({
    super.key,
    required this.icon,
    required this.colorA,
    required this.colorB,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: XbDeco.icon(colorA, colorB, radius: size * 0.31),
      child: Icon(icon, size: size * 0.5, color: Colors.white),
    );
  }
}

/// 列表行：图标 + 标题 + 副标题 + 右侧
class XbRow extends StatelessWidget {
  final IconData icon;
  final Color colorA;
  final Color colorB;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showArrow;

  const XbRow({
    super.key,
    required this.icon,
    this.colorA = XbColors.brand,
    this.colorB = const Color(0xFF5B34C9),
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showArrow = true,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            XbIconBlock(icon: icon, colorA: colorA, colorB: colorB),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: XbColors.text)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(subtitle!, style: XbText.tiny),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
            if (showArrow)
              const Icon(Icons.chevron_right_rounded, size: 20, color: XbColors.textDim),
          ],
        ),
      ),
    );
  }
}

/// 分段选择（智能分流 / 全局模式 / TUN）
class XbSegmented extends StatelessWidget {
  final int selected;
  final List<String> labels;
  final ValueChanged<int> onChanged;
  final Widget? tail;

  const XbSegmented({
    super.key,
    required this.selected,
    required this.labels,
    required this.onChanged,
    this.tail,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: Container(
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: selected == i ? XbColors.brandGradient : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected == i ? FontWeight.w600 : FontWeight.w400,
                      color: selected == i ? Colors.white : const Color(0xFFA9B3CE),
                    ),
                  ),
                ),
              ),
            ),
          if (tail != null) ...[
            const SizedBox(width: 6),
            tail!,
          ],
        ],
      ),
    );
  }
}

/// 底部胶囊导航（4 项：首页 / 节点 / 商店 / 我的）
class XbBottomBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const XbBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const _items = [
    (Icons.home_rounded, '首页'),
    (Icons.public_rounded, '节点'),
    (Icons.shopping_bag_rounded, '商店'),
    (Icons.person_rounded, '我的'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: Container(
          height: 66,
          decoration: BoxDecoration(
            color: const Color(0xFF101633).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(33),
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 34,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: selectedIndex == i ? XbColors.brandGradient : null,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _items[i].$1,
                            size: 19,
                            color: selectedIndex == i ? Colors.white : XbColors.textSub,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _items[i].$2,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight:
                                selectedIndex == i ? FontWeight.w600 : FontWeight.w400,
                            color: selectedIndex == i ? Colors.white : XbColors.textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 小标题
class XbSectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const XbSectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Text(text, style: XbText.label),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
