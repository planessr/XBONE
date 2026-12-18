import 'package:fl_clash/views/proxies/proxies.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'package:flutter/material.dart';

/// 节点页（复刻稿：标题 + 工具按钮 + 节点列表）
class XbServersPage extends StatelessWidget {
  const XbServersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: XbColors.bg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [XbColors.bgTop, XbColors.bg],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: Row(
                  children: [
                    const Text('节点', style: XbText.h1),
                    const Spacer(),
                    Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: XbDeco.pill(),
                      child: Row(
                        children: const [
                          Icon(Icons.build_circle_outlined,
                              size: 16, color: XbColors.text),
                          SizedBox(width: 6),
                          Text('工具',
                              style: TextStyle(
                                  fontSize: 12.5, color: XbColors.text)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Expanded(child: ProxiesView()),
            ],
          ),
        ),
      ),
    );
  }
}
