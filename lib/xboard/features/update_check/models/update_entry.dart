/// 单条版本更新记录（来自 GitHub 提交）。
/// 每条只挂自己那次提交的短哈希与提交说明，不再向上累积历史改动，
/// 避免历史版本卡片把最新版本的内容重复列一遍。
class UpdateEntry {
  /// 完整提交哈希
  final String sha;

  /// 提交说明首行（commit message 第一行）
  final String message;

  /// 提交时间（ISO8601），可能为空
  final DateTime? date;

  /// 是否为最新版本
  final bool isLatest;

  const UpdateEntry({
    required this.sha,
    required this.message,
    this.date,
    this.isLatest = false,
  });

  /// 短哈希：前 7 位，展示在卡片标题上
  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;

  factory UpdateEntry.fromJson(Map<String, dynamic> json, {bool isLatest = false}) {
    final commit = (json['commit'] as Map<String, dynamic>?) ?? const {};
    final message = (commit['message'] as String? ?? '').trim();
    final firstLine = message.split('\n').first.trim();
    DateTime? date;
    final dateStr = (commit['committer'] as Map<String, dynamic>?)?['date'] as String?;
    if (dateStr != null) {
      date = DateTime.tryParse(dateStr);
    }
    return UpdateEntry(
      sha: (json['sha'] as String? ?? '').trim(),
      message: firstLine,
      date: date,
      isLatest: isLatest,
    );
  }
}
