import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
          // 品牌 logo：整块黑底原图，不抠图、不做渐变底，避免浅色模式下露白
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Image.asset(
              'assets/images/xbone_logo.png',
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
            ),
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
                    border: Border.all(color: XbColors.outline),
                  ),
                  child: Icon(Icons.notifications_none_rounded,
                      size: 20, color: XbColors.text),
                ),
                if (hasNotice)
                  Positioned(
                    right: 11,
                    top: 10,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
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
    Widget content = Container(
      padding: padding,
      decoration: gradient != null
          ? BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: border ?? XbColors.outline),
            )
          : XbDeco.card(radius: radius, color: color, border: border),
      child: child,
    );
    if (XbColors.glass && gradient == null) {
      content = XbGlass(
        radius: radius,
        color: color == null ? null : color!.withValues(alpha: 0.62),
        border: border,
        child: content,
      );
    }
    if (onTap == null) return content;
    return GestureDetector(
        onTap: onTap, behavior: HitTestBehavior.opaque, child: content);
  }
}

/// 方形渐变图标块
class XbIconBlock extends StatelessWidget {
  final IconData icon;
  final Color? colorA;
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
      decoration:
          XbDeco.icon(colorA ?? XbColors.brand, colorB, radius: size * 0.31),
      child: Icon(icon, size: size * 0.5, color: Colors.white),
    );
  }
}

/// 列表行：图标 + 标题 + 副标题 + 右侧
class XbRow extends StatelessWidget {
  final IconData icon;
  final Color? colorA;
  final Color colorB;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showArrow;

  const XbRow({
    super.key,
    required this.icon,
    this.colorA,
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
                      style: TextStyle(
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
              Icon(Icons.chevron_right_rounded,
                  size: 20, color: XbColors.textDim),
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
        color: XbColors.outline,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: XbColors.outline),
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
                      fontWeight:
                          selected == i ? FontWeight.w600 : FontWeight.w400,
                      color: selected == i
                          ? Colors.white
                          : const Color(0xFFA9B3CE),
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
    (Icons.home_rounded, '首页', 'Home'),
    (Icons.shopping_bag_rounded, '商店', 'Store'),
    (Icons.person_rounded, '我的', 'Me'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: XbGlass(
          radius: 33,
          blur: 26,
          color: XbColors.isLight
              ? Colors.white.withValues(alpha: 0.97)
              : const Color(0xFF151B3D).withValues(alpha: 0.92),
          shadow: BoxShadow(
            color:
                Colors.black.withValues(alpha: XbColors.isLight ? 0.10 : 0.35),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
          child: SizedBox(
            height: 66,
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
                              gradient: selectedIndex == i
                                  ? XbColors.brandGradient
                                  : null,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _items[i].$1,
                              size: 19,
                              color: selectedIndex == i
                                  ? Colors.white
                                  : XbColors.textSub,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.xb(_items[i].$2, _items[i].$3),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: selectedIndex == i
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              // 选中项文字直接落在胶囊底色上：浅色模式下底是白玻璃，
                              // 再写白字就看不见了，浅色用品牌色、深色才用白色。
                              color: selectedIndex == i
                                  ? (XbColors.isLight
                                      ? XbColors.brand
                                      : Colors.white)
                                  : XbColors.textSub,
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

/// 页面骨架：深色渐变底 + 安全区
class XbScaffold extends ConsumerWidget {
  final Widget child;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  const XbScaffold({
    super.key,
    required this.child,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 换肤时立即重建，避免要重启 APP 才生效
    ref.watch(xbThemeTickProvider);
    return Scaffold(
      backgroundColor: XbColors.bg,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      bottomNavigationBar: bottomNavigationBar,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [XbColors.bgTop, XbColors.bg],
          ),
        ),
        child: SafeArea(top: true, bottom: false, child: child),
      ),
    );
  }
}

/// 二级页头部：返回箭头 + 居中标题 + 右侧动作
class XbHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  const XbHeader({super.key, required this.title, this.onBack, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
      child: SizedBox(
        height: 46,
        child: Row(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBack ??
                  () {
                    final navigator = Navigator.of(context);
                    if (navigator.canPop()) navigator.pop();
                  },
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(Icons.arrow_back_rounded,
                    size: 22, color: XbColors.text),
              ),
            ),
            Expanded(
              child: Center(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: XbColors.text,
                  ),
                ),
              ),
            ),
            trailing ?? const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}

/// 绿/灰胶囊开关（与首页 TUN 开关同一套视觉）
class XbSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? onColor;

  const XbSwitch({
    super.key,
    required this.value,
    this.onChanged,
    this.onColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 46,
        height: 27,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value
              ? (onColor ?? XbColors.ok)
              : (XbColors.isLight
                  ? const Color(0xFFDDE3F0)
                  : const Color(0xFF2A3150)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 21,
            height: 21,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

/// 可选中的胶囊标签
class XbChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  const XbChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? null : XbColors.outline,
          gradient: selected ? XbColors.brandGradient : null,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? Colors.transparent : XbColors.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon,
                  size: 14, color: selected ? Colors.white : XbColors.textSub),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? Colors.white : const Color(0xFFC1C9E2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 图标 + 标签 + 数值的小统计块（邀请页 2×2 用）
class XbStatTile extends StatelessWidget {
  final IconData icon;
  final Color? colorA;
  final Color colorB;
  final String label;
  final String value;
  final Color? valueColor;

  const XbStatTile({
    super.key,
    required this.icon,
    required this.colorA,
    required this.colorB,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return XbCard(
      padding: const EdgeInsets.all(12),
      radius: 16,
      child: Row(
        children: [
          XbIconBlock(icon: icon, colorA: colorA, colorB: colorB, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: XbText.tiny),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: valueColor ?? XbColors.text,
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

/// 浅蓝描边提示框
class XbNotice extends StatelessWidget {
  final String text;
  final IconData icon;

  const XbNotice(
      {super.key, required this.text, this.icon = Icons.info_outline_rounded});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: XbColors.brand.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: XbColors.brandSoft.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: XbColors.brandSoft),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                height: 1.55,
                color: Color(0xFFAEB9DC),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 主按钮（蓝紫渐变）
class XbPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;

  const XbPrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.height = 46,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: XbColors.brandGradient,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: XbColors.brand.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 7),
            ],
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 次级按钮（半透明底）
class XbSoftButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;

  const XbSoftButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.height = 46,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: Colors.white),
              const SizedBox(width: 7),
            ],
            Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 深色输入框
class XbField extends StatelessWidget {
  final TextEditingController? controller;
  final String hint;
  final int minLines;
  final int maxLines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;

  const XbField({
    super.key,
    this.controller,
    required this.hint,
    this.minLines = 1,
    this.maxLines = 1,
    this.maxLength,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
      decoration: BoxDecoration(
        color: XbColors.outline,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: XbColors.outline),
      ),
      child: TextField(
        controller: controller,
        minLines: minLines,
        maxLines: maxLines,
        maxLength: maxLength,
        onChanged: onChanged,
        style: TextStyle(fontSize: 13.5, color: XbColors.text, height: 1.5),
        cursorColor: XbColors.brandSoft,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13, color: XbColors.textDim),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          counterStyle: TextStyle(fontSize: 10, color: XbColors.textDim),
        ),
      ),
    );
  }
}

/// 趋势柱状图数据
class XbBarDatum {
  final String label;
  final int up;
  final int down;

  /// 点中这根柱子时显示的一行说明（由调用方格式化好单位）
  final String? tip;

  const XbBarDatum({
    required this.label,
    required this.up,
    required this.down,
    this.tip,
  });

  int get total => up + down;
}

/// 上行 / 下行堆叠柱状图（点柱子可看当天用量）
class XbBarChart extends StatefulWidget {
  final List<XbBarDatum> data;
  final double height;

  const XbBarChart({super.key, required this.data, this.height = 132});

  @override
  State<XbBarChart> createState() => _XbBarChartState();
}

class _XbBarChartState extends State<XbBarChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Text(context.xb('暂无记录', 'No data'), style: XbText.tiny),
        ),
      );
    }
    final selected =
        _selected != null && _selected! < data.length ? data[_selected!] : null;
    final maxTotal =
        data.map((e) => e.total).fold<int>(1, (a, b) => a > b ? a : b);
    const tipHeight = 18.0;
    final barArea = widget.height - 34 - tipHeight;
    return SizedBox(
      height: widget.height,
      child: Column(
        children: [
          SizedBox(
            height: tipHeight,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                selected?.tip ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: XbColors.textSub,
                ),
              ),
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < data.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(
                        () => _selected = _selected == i ? null : i,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      height: barArea * (data[i].up / maxTotal),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF7C5CFF),
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(4),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      height:
                                          barArea * (data[i].down / maxTotal),
                                      decoration: BoxDecoration(
                                        color: _selected == i
                                            ? XbColors.blue
                                            : XbColors.blue
                                                .withValues(alpha: 0.85),
                                        border: _selected == i
                                            ? Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.9),
                                                width: 1.2,
                                              )
                                            : null,
                                        borderRadius: BorderRadius.vertical(
                                          bottom: Radius.circular(
                                            data[i].up > 0 ? 0 : 4,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              data[i].label,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: _selected == i
                                    ? XbColors.text
                                    : XbColors.textDim,
                                fontWeight: _selected == i
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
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
