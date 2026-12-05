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

/// 拉取知识库文章，按分类分组返回。
final knowledgeProvider = FutureProvider.autoDispose<Map<String, List<KnowledgeArticle>>>(
  (ref) async {
    const path = '/api/v1/user/knowledge/fetch';
    _logger.info('[知识库] 请求文章列表: GET $path');
    try {
      final sdk = await ref.watch(xboardSdkProvider.future);
      final result = await sdk.httpService.getRequest(path);

      final dynamic data = result['data'];
      final Map<String, List<KnowledgeArticle>> grouped = {};
      if (data is Map) {
        data.forEach((category, items) {
          final list = items is List ? items : const [];
          grouped['$category'] = list
              .map((e) => KnowledgeArticle.fromJson(e as Map<String, dynamic>))
              .toList();
        });
      }
      final total = grouped.values.fold<int>(0, (s, l) => s + l.length);
      _logger.info('[知识库] 响应成功: 分组=${grouped.keys.toList()}, 文章数=$total');
      _logger.debug('[知识库] 原始响应: $result');
      return grouped;
    } catch (e) {
      _logger.error('[知识库] 拉取文章列表失败', e);
      rethrow;
    }
  },
);
