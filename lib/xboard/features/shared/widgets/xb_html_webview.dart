import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'xb_html_content.dart';

/// 用系统 WebView 渲染后台 HTML（套餐说明 / 公告等）。
///
/// 为什么单独做一层：后台编辑器写的是带 `linear-gradient`、`box-shadow`、
/// 圆角按钮的 HTML，Flutter 的 HTML 渲染器只能还原文字级样式，渐变这类
/// CSS 会丢；交给 WebView 才能和浏览器里看到的一致。
/// 高度由页面内的 JS 上报，外部用 SizedBox 撑开，页面本身不滚动。
class XbHtmlWebView extends StatefulWidget {
  final String html;

  /// 正文默认文字色（HTML 未指定颜色时生效）
  final Color textColor;
  final double fontSize;

  /// 加载前与测量失败时的占位高度
  final double minHeight;

  /// 高度上限：WebView 在切主题/重建时偶尔会回报异常大的高度，
  /// 这里钳住，避免卡片被拉长
  final double maxHeight;

  const XbHtmlWebView({
    super.key,
    required this.html,
    required this.textColor,
    this.fontSize = 13,
    this.minHeight = 120,
    this.maxHeight = 720,
  });

  /// 只有移动端有可用的系统 WebView；桌面端走 Flutter 渲染分支
  static bool get isSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  State<XbHtmlWebView> createState() => _XbHtmlWebViewState();
}

class _XbHtmlWebViewState extends State<XbHtmlWebView> {
  late final WebViewController _controller;
  double _height = 0;

  @override
  void initState() {
    super.initState();
    _height = widget.minHeight;

    final color = widget.textColor;
    final hex =
        '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

    final document = '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<style>
  html, body {
    margin: 0;
    padding: 0;
    background: transparent;
    color: $hex;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "PingFang SC", "Microsoft YaHei", sans-serif;
    font-size: ${widget.fontSize}px;
    line-height: 1.6;
    word-break: break-word;
    overflow-wrap: anywhere;
    -webkit-text-size-adjust: 100%;
  }
  img, video, iframe, table { max-width: 100%; }
  img, video { height: auto; }
  a { color: #596DEB; }
  table { border-collapse: collapse; }
</style>
</head>
<body>
${widget.html}
<script>
  (function () {
    function measure() {
      if (window.innerWidth < 80 || !document.body) return;
      var rect = document.body.getBoundingClientRect();
      var h = Math.ceil(rect.height);
      if (h > 10) {
        window.XbHeight.postMessage(String(h + 1));
      }
    }
    window.addEventListener('load', measure);
    window.addEventListener('resize', measure);
    if (window.ResizeObserver && document.body) {
      new ResizeObserver(measure).observe(document.body);
    }
    [40, 160, 400, 800, 1500].forEach(function (t) { setTimeout(measure, t); });
  })();
</script>
</body>
</html>
''';

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel(
        'XbHeight',
        onMessageReceived: (message) {
          final parsed = double.tryParse(message.message.trim());
          if (parsed == null || parsed <= 0) return;
          if (!mounted) return;

          // 主题切换 / PlatformView 重建时会回报一次离谱的高度，钳住上限，
          // 否则卡片会被拉得很长（要退 App 才恢复）
          final clamped =
              parsed.clamp(widget.minHeight, widget.maxHeight).toDouble();
          if ((clamped - _height).abs() < 1) return;
          setState(() => _height = clamped);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final url = request.url;
            // 只允许首屏（about:blank / data）加载，其余链接交给系统浏览器
            if (url.startsWith('about:') || url.startsWith('data:')) {
              return NavigationDecision.navigate;
            }
            XbHtmlContent.openExternal(url);
            return NavigationDecision.prevent;
          },
        ),
      );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.loadHtmlString(document);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height,
      width: double.infinity,
      child: WebViewWidget(controller: _controller),
    );
  }
}
