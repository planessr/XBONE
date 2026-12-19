import 'build_info.g.dart';

/// 构建信息：版本以提交短哈希对外展示（和线上更新页一致）
class XbBuild {
  static String get hash => XbBuildInfo.hash;

  static DateTime? get builtAt => DateTime.tryParse(XbBuildInfo.builtAt);

  static bool get hasHash => XbBuildInfo.hash.isNotEmpty;

  /// 当前版本标签：优先提交哈希，退化到 pubspec 版本号
  static String label(String fallbackVersion) =>
      hasHash ? XbBuildInfo.hash : fallbackVersion;
}
