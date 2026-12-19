/// 一条版本记录（当前版本 / 历史版本共用）
class UpdateEntry {
  final String version;
  final DateTime? publishedAt;
  final String notes;
  final String? sha256;
  final int? size;

  const UpdateEntry({
    required this.version,
    this.publishedAt,
    this.notes = '',
    this.sha256,
    this.size,
  });

  bool get hasNotes => notes.trim().isNotEmpty;

  /// 只展示前 16 位，和设计稿一致
  String? get sha256Short {
    final v = sha256;
    if (v == null) return null;
    final cleaned = v.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (cleaned.isEmpty) return null;
    return cleaned.length <= 16 ? cleaned : cleaned.substring(0, 16);
  }

  String get sizeText {
    final s = size;
    if (s == null || s <= 0) return '';
    final mb = s / 1024 / 1024;
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    return '${(s / 1024).toStringAsFixed(0)} KB';
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'published_at': publishedAt?.toIso8601String(),
        'notes': notes,
        'sha256': sha256,
        'size': size,
      };

  static UpdateEntry? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final version = (raw['version'] ?? raw['tag_name'] ?? raw['name'] ?? '')
        .toString()
        .replaceAll(RegExp(r'^v'), '')
        .trim();
    if (version.isEmpty) return null;
    DateTime? date;
    final rawDate =
        raw['published_at'] ?? raw['date'] ?? raw['released_at'] ?? raw['time'];
    if (rawDate != null) {
      date = DateTime.tryParse(rawDate.toString())?.toLocal();
    }
    final notes = (raw['notes'] ??
            raw['changelog'] ??
            raw['body'] ??
            raw['release_notes'] ??
            '')
        .toString();
    final sha = raw['sha256']?.toString();
    int? size;
    final rawSize = raw['size'];
    if (rawSize is num) size = rawSize.toInt();
    if (size == null && raw['assets'] is List) {
      for (final a in raw['assets']) {
        if (a is Map && a['size'] is num) {
          final s = (a['size'] as num).toInt();
          if (size == null || s > size) size = s;
        }
      }
    }
    return UpdateEntry(
      version: version,
      publishedAt: date,
      notes: notes,
      sha256: sha,
      size: size,
    );
  }
}

/// 页面一次加载的全部数据
class UpdateHistoryResult {
  /// 已按时间倒序，且保证当前版本在最前面
  final List<UpdateEntry> entries;
  final String currentVersion;
  final UpdateEntry? latest;
  final bool hasUpdate;
  final String? downloadUrl;
  final bool fromCache;

  const UpdateHistoryResult({
    required this.entries,
    required this.currentVersion,
    this.latest,
    this.hasUpdate = false,
    this.downloadUrl,
    this.fromCache = false,
  });

  UpdateEntry? get current => entries.isEmpty
      ? null
      : entries.firstWhere(
          (e) => e.version == currentVersion,
          orElse: () => entries.first,
        );
}
