import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';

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
    final sdk = await ref.watch(xboardSdkProvider.future);
    final result = await sdk.httpService
        .getRequest('/api/v1/user/knowledge/fetch');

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
    return grouped;
  },
);
