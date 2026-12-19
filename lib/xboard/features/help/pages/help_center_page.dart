import 'package:flutter/material.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_clash/xboard/features/help/providers/knowledge_provider.dart';

/// 帮助中心：对接 Xboard 知识库文章列表。
class HelpCenterPage extends ConsumerWidget {
  const HelpCenterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncKnowledge = ref.watch(knowledgeProvider);

    return Scaffold(
      appBar: AppBar(title: Text(context.xb('帮助中心', 'Help center'))),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(knowledgeProvider.future),
        child: asyncKnowledge.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 80),
              Center(
                child: Column(
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 48),
                    const SizedBox(height: 16),
                    Text(context.xb('获取帮助内容失败', 'Failed to load help'),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text('$e',
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 13)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.refresh(knowledgeProvider.future),
                      child: Text(context.xb('重新获取', 'Retry')),
                    ),
                  ],
                ),
              ),
            ],
          ),
          data: (grouped) {
            final entries = grouped.entries.toList();
            if (entries.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: 80),
                  Center(
                    child: Column(
                      children: [
                        Icon(Icons.menu_book_outlined,
                            color: Colors.grey, size: 48),
                        SizedBox(height: 16),
                        Text(context.xb('暂无帮助内容', 'No help content yet')),
                      ],
                    ),
                  ),
                ],
              );
            }

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                for (final entry in entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12, top: 4),
                    child: Text(
                      entry.key,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      children: [
                        for (var i = 0; i < entry.value.length; i++)
                          _ArticleRow(
                            article: entry.value[i],
                            showDivider: i != entry.value.length - 1,
                            onTap: () => context.push(
                              '/knowledge/detail',
                              extra: entry.value[i],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ArticleRow extends StatelessWidget {
  final KnowledgeArticle article;
  final bool showDivider;
  final VoidCallback onTap;

  const _ArticleRow({
    required this.article,
    required this.showDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: showDivider
            ? const BoxDecoration(
                border: Border(
                    bottom: BorderSide(color: Color(0x11000000), width: 1)),
              )
            : null,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.article_outlined,
                  color: Colors.green, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                article.title,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              ),
            ),
            const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
