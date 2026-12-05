import 'package:flutter/material.dart';

/// 帮助中心占位页：教程 / 常见问题内容待补充
class HelpCenterPage extends StatelessWidget {
  const HelpCenterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('帮助中心'),
        centerTitle: true,
      ),
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.help_outline, size: 56, color: Colors.grey),
            SizedBox(height: 16),
            Text('使用教程与常见问题'),
            SizedBox(height: 8),
            Text('教程整理中，敬请期待', style: TextStyle(color: Colors.grey, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
