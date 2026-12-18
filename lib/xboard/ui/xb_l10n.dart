import 'package:flutter/widgets.dart';

/// 极简双语：中文环境取中文，其余语言取英文。
/// 用法：`context.xb('中文', 'English')`
extension XbL10n on BuildContext {
  bool get xbZh => Localizations.localeOf(this).languageCode == 'zh';

  String xb(String zh, String en) => xbZh ? zh : en;
}
