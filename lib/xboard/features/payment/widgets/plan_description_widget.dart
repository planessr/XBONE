import 'package:fl_clash/xboard/features/shared/widgets/xb_html_content.dart';
import 'package:flutter/material.dart';

/// 套餐说明：后端 content 字段是后台编辑器写的 HTML / Markdown，
/// 统一交给 XbHtmlContent 渲染（含链接跳转），不再按纯文本显示源码。
class PlanDescriptionWidget extends StatelessWidget {
  final String content;

  /// true：按后台 HTML 原样渲染（渐变卡片、按钮都能还原），详情页用；
  /// false：列表里用，渲染更快
  final bool rich;

  /// WebView 高度上限，列表卡片传小一点
  final double maxHeight;

  const PlanDescriptionWidget({
    super.key,
    required this.content,
    this.rich = false,
    this.maxHeight = 720,
  });

  @override
  Widget build(BuildContext context) {
    return XbHtmlContent(
      content: content,
      rich: rich,
      maxHeight: maxHeight,
      textStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 13,
        height: 1.6,
      ),
    );
  }
}
