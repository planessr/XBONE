import 'package:fl_clash/xboard/features/shared/styles/html_styles.dart';
import 'package:fl_clash/xboard/features/shared/styles/markdown_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';

/// 后端内容渲染：套餐描述 / 公告都是后台编辑器写的富文本，
/// 既可能是 HTML（面板支持 HTML），也可能是 Markdown / 纯文本。
/// 这里统一判断后选渲染器，避免把标签源码直接显示给用户。
class XbHtmlContent extends StatelessWidget {
  final String content;

  /// 纯文本/Markdown 分支的文本样式（HTML 分支由主题决定）
  final TextStyle? textStyle;
  final EdgeInsetsGeometry padding;
  final ScrollPhysics? physics;

  const XbHtmlContent({
    super.key,
    required this.content,
    this.textStyle,
    this.padding = EdgeInsets.zero,
    this.physics,
  });

  /// 常见 HTML 标签检测
  static final RegExp _htmlTagPattern = RegExp(
    r'<(p|div|span|h[1-6]|ul|ol|li|br|hr|strong|b|em|i|u|a|img|table|tr|td|th|blockquote|pre|code|section|font|center)\b',
    caseSensitive: false,
  );

  static bool looksLikeHtml(String text) =>
      _htmlTagPattern.hasMatch(text.trim());

  /// 去掉标签与常见实体，用于单行摘要（横幅滚动条等）
  static String stripHtml(String text) {
    return text
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
        .replaceAll(
            RegExp(r'</(p|div|li|tr|h[1-6])>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> _openLink(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = content.trim();
    if (text.isEmpty) return const SizedBox.shrink();

    final child = looksLikeHtml(text)
        ? NoticeHtmlStyles.buildNoticeHtml(
            context: context,
            htmlContent: text,
            onTapUrl: (url) {
              if (url != null) _openLink(url);
              return true;
            },
          )
        : MarkdownBody(
            data: text,
            physics: physics,
            styleSheet:
                NoticeMarkdownStyles.getNoticeContentStyle(context).copyWith(
              p: textStyle ??
                  TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.6,
                  ),
            ),
          );

    if (padding == EdgeInsets.zero) return child;
    return Padding(padding: padding, child: child);
  }
}
