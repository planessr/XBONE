import 'package:fl_clash/xboard/features/shared/widgets/xb_html_content.dart';
import 'package:flutter/material.dart';

/// 套餐说明：后端 content 字段是后台编辑器写的 HTML / Markdown，
/// 统一交给 XbHtmlContent 渲染（含链接跳转），不再按纯文本显示源码。
class PlanDescriptionWidget extends StatelessWidget {
  final String content;

  const PlanDescriptionWidget({
    super.key,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    return XbHtmlContent(
      content: content,
      textStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 13,
        height: 1.6,
      ),
    );
  }
}
