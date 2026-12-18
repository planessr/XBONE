import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';
import 'package:fl_clash/xboard/core/core.dart';

final _logger = FileLogger('knowledge_provider.dart');

/// 知识库文章（来自 `/api/v1/user/knowledge/fetch`）。
class KnowledgeArticle {
  final int id;
  final String category;
  final String title;
  final String body;
  final int? updatedAt;

  const KnowledgeArticle({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    this.updatedAt,
  });

  factory KnowledgeArticle.fromJson(Map<String, dynamic> json) {
    return KnowledgeArticle(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      category: '${json['category'] ?? ''}',
      title: '${json['title'] ?? ''}',
      body: '${json['body'] ?? ''}',
      updatedAt: json['updated_at'] is num
          ? (json['updated_at'] as num).toInt()
          : null,
    );
  }
}

Map<String, List<KnowledgeArticle>> _parseGrouped(dynamic data) {
  final grouped = <String, List<KnowledgeArticle>>{};
  if (data is Map) {
    data.forEach((category, items) {
      final list = items is List ? items : const [];
      grouped['$category'] = list
          .map((e) => KnowledgeArticle.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  } else if (data is List) {
    final list = data
        .map((e) => KnowledgeArticle.fromJson(e as Map<String, dynamic>))
        .toList();
    if (list.isNotEmpty) grouped['其他'] = list;
  }
  return grouped;
}

/// 拉取知识库文章，按分类分组返回。
///
/// 后端列表会按 `language` 过滤；客户端先按简体中文 `zh-CN` 请求，
/// 若为空再不带语言兜底一次，兼容语言字段为空的历史数据。
final knowledgeProvider =
    FutureProvider.autoDispose<Map<String, List<KnowledgeArticle>>>(
  (ref) async {
    const basePath = '/api/v1/user/knowledge/fetch';
    const candidates = ['zh-CN', null];

    try {
      Map<String, List<KnowledgeArticle>> grouped = {};
      for (final language in candidates) {
        final path =
            language == null ? basePath : '$basePath?language=$language';
        _logger.info('[知识库] 请求文章列表: GET $path');
        final sdk = await ref.watch(xboardSdkProvider.future);
        final result = await sdk.httpService.getRequest(path);
        grouped = _parseGrouped(result['data']);
        final total = grouped.values.fold<int>(0, (s, l) => s + l.length);
        _logger.info(
          '[知识库] language=$language 响应成功: 分组=${grouped.keys.toList()}, 文章数=$total',
        );
        if (total > 0) {
          _logger.debug('[知识库] 原始响应: $result');
          return grouped;
        }
      }
      _logger.warning('[知识库] 各语言候选均无文章，后端可能未发布公开文章或语言不匹配');
      return grouped;
    } catch (e) {
      _logger.error('[知识库] 拉取文章列表失败', e);
      rethrow;
    }
  },
);
