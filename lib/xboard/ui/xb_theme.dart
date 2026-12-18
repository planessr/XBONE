import 'package:flutter/material.dart';

/// NexPath 复刻配色（按真机取色）
class XbColors {
  static const bg = Color(0xFF080D20);
  static const bgTop = Color(0xFF0B1130);
  static const card = Color(0xFF1A1F36);
  static const cardSoft = Color(0xFF1E2440);
  static const line = Color(0xFF222A47);
  static const text = Color(0xFFE8ECF8);
  static const textSub = Color(0xFF8E9AB8);
  static const textDim = Color(0xFF6C7896);
  static const brand = Color(0xFF5148CC);
  static const brandSoft = Color(0xFF596DEB);
  static const purple = Color(0xFF7C3AED);
  static const ok = Color(0xFF37D67A);
  static const warn = Color(0xFFDC9011);
  static const danger = Color(0xFFF04452);
  static const blue = Color(0xFF4E7CF6);
  static const teal = Color(0xFF2DD4BF);

  static const brandGradient = LinearGradient(
    colors: [Color(0xFF596DEB), Color(0xFF4A3FC8)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const cardGradient = LinearGradient(
    colors: [Color(0xFF1F2A55), Color(0xFF2A2660)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class XbDeco {
  static BoxDecoration card({double radius = 18, Color? color, Color? border}) {
    return BoxDecoration(
      color: color ?? XbColors.card.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: border ?? Colors.white.withValues(alpha: 0.07),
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
  static const title = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: XbColors.text,
  );
  static const h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    color: XbColors.text,
    letterSpacing: 0.3,
  );
  static const body = TextStyle(fontSize: 14, color: XbColors.text);
  static const sub =
      TextStyle(fontSize: 11.5, color: XbColors.textSub, height: 1.5);
  static const tiny = TextStyle(fontSize: 10.5, color: XbColors.textDim);
  static const label =
      TextStyle(fontSize: 12, color: XbColors.textSub, letterSpacing: 0.3);
}
