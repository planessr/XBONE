import 'package:flutter/material.dart';
import 'package:fl_clash/xboard/features/help/providers/knowledge_provider.dart';
import 'package:fl_clash/xboard/features/shared/styles/html_styles.dart';

/// 知识库文章详情页：展示单篇帮助正文（HTML）。
class KnowledgeDetailPage extends StatelessWidget {
  final KnowledgeArticle article;

  const KnowledgeDetailPage({super.key, required this.article});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(article.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (article.category.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  article.category,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            NoticeHtmlStyles.buildNoticeHtml(
              context: context,
              htmlContent: article.body,
              onTapUrl: null,
            ),
          ],
        ),
      ),
    );
  }
}
