import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 主题切换计数：页面 watch 它即可在换肤瞬间同步刷新
final xbThemeTickProvider = StateProvider<int>((ref) => 0);

/// XBONE 配色：深色 / 浅色两套，跟随「设置 → 主题」实时切换
class XbColors {
  static bool isLight = false;

  static Color bg = _darkBg;
  static Color bgTop = _darkBgTop;
  static Color card = _darkCard;
  static Color cardSoft = _darkCardSoft;
  static Color line = _darkLine;
  static Color text = _darkText;
  static Color textSub = _darkTextSub;
  static Color textDim = _darkTextDim;

  static const _darkBg = Color(0xFF080D20);
  static const _darkBgTop = Color(0xFF0B1130);
  static const _darkCard = Color(0xFF1A1F36);
  static const _darkCardSoft = Color(0xFF1E2440);
  static const _darkLine = Color(0xFF222A47);
  static const _darkText = Color(0xFFE8ECF8);
  static const _darkTextSub = Color(0xFF8E9AB8);
  static const _darkTextDim = Color(0xFF6C7896);

  static const _lightBg = Color(0xFFF2F4FA);
  static const _lightBgTop = Color(0xFFFFFFFF);
  static const _lightCard = Color(0xFFFFFFFF);
  static const _lightCardSoft = Color(0xFFF0F3FA);
  static const _lightLine = Color(0xFFE1E6F0);
  static const _lightText = Color(0xFF0F1730);
  static const _lightTextSub = Color(0xFF5C6784);
  static const _lightTextDim = Color(0xFF8A94AA);

  static const brand = Color(0xFF5148CC);
  static const brandSoft = Color(0xFF596DEB);
  static const purple = Color(0xFF7C3AED);
  static const ok = Color(0xFF37D67A);
  static const warn = Color(0xFFDC9011);
  static const danger = Color(0xFFF04452);
  static const blue = Color(0xFF4E7CF6);
  static const teal = Color(0xFF2DD4BF);

  /// 切换调色板（在 App 根 build 时调用）
  static void apply({required bool light}) {
    isLight = light;
    bg = light ? _lightBg : _darkBg;
    bgTop = light ? _lightBgTop : _darkBgTop;
    card = light ? _lightCard : _darkCard;
    cardSoft = light ? _lightCardSoft : _darkCardSoft;
    line = light ? _lightLine : _darkLine;
    text = light ? _lightText : _darkText;
    textSub = light ? _lightTextSub : _darkTextSub;
    textDim = light ? _lightTextDim : _darkTextDim;
  }

  /// 卡片底色（浅色下用半透明白做毛玻璃，深色下半透明）
  static Color get cardFill => isLight
      ? Colors.white.withValues(alpha: 0.62)
      : _darkCard.withValues(alpha: 0.72);

  /// 卡片是否需要毛玻璃
  static bool get glass => isLight;

  /// 渐变卡片上的文字色
  static Color get onCard => isLight ? _lightText : Colors.white;

  /// 渐变卡片上的次级文字
  static Color get onCardSub =>
      isLight ? const Color(0xFF4A5480) : const Color(0xFFC6CDF0);

  /// 主视觉渐变卡（浅色下改成柔和淡紫）
  static LinearGradient get cardGradient => isLight
      ? const LinearGradient(
          colors: [Color(0xFFF6F4FF), Color(0xFFE9ECFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFF1F2A55), Color(0xFF2A2660)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

  /// 输入框底色
  static Color get fieldFill =>
      isLight ? const Color(0xFFF5F7FC) : Colors.white.withValues(alpha: 0.04);

  /// 描边色
  static Color get outline =>
      isLight ? _lightLine : Colors.white.withValues(alpha: 0.07);

  static const brandGradient = LinearGradient(
    colors: [Color(0xFF596DEB), Color(0xFF4A3FC8)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}

/// 毛玻璃容器（浅色模式下给卡片/底栏用）
class XbGlass extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final Color? color;
  final Color? border;
  final BoxShadow? shadow;
  final EdgeInsetsGeometry? padding;

  const XbGlass({
    super.key,
    required this.child,
    this.radius = 20,
    this.blur = 22,
    this.color,
    this.border,
    this.shadow,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final radiusValue = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radiusValue,
        boxShadow: [
          shadow ??
              const BoxShadow(
                  color: Color(0x0F000000),
                  blurRadius: 20,
                  offset: Offset(0, 6))
        ],
      ),
      child: ClipRRect(
        borderRadius: radiusValue,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color ??
                  (XbColors.isLight
                      ? Colors.white.withValues(alpha: 0.62)
                      : XbColors.bg.withValues(alpha: 0.55)),
              borderRadius: radiusValue,
              border: Border.all(color: border ?? XbColors.outline),
            ),
            child: padding == null
                ? child
                : Padding(padding: padding!, child: child),
          ),
        ),
      ),
    );
  }
}

class XbDeco {
  static BoxDecoration card({double radius = 18, Color? color, Color? border}) {
    return BoxDecoration(
      color: color ?? XbColors.cardFill,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: border ?? XbColors.outline,
      ),
    );
  }

  static BoxDecoration icon(Color a, Color b, {double radius = 12}) {
    return BoxDecoration(
      gradient: LinearGradient(
        colors: [a, b],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(radius),
    );
  }

  static BoxDecoration pill({Color? color}) {
    return BoxDecoration(
      color: color ?? Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(10),
    );
  }
}

class XbText {
  static TextStyle get title => TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: XbColors.text,
      );
  static TextStyle get h1 => TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: XbColors.text,
        letterSpacing: 0.3,
      );
  static TextStyle get body => TextStyle(fontSize: 14, color: XbColors.text);
  static TextStyle get sub =>
      TextStyle(fontSize: 11.5, color: XbColors.textSub, height: 1.5);
  static TextStyle get tiny =>
      TextStyle(fontSize: 10.5, color: XbColors.textDim);
  static TextStyle get label =>
      TextStyle(fontSize: 12, color: XbColors.textSub, letterSpacing: 0.3);
}
