import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/support/crisp_service.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 联系客服（二级页）：工单 / 在线客服（Crisp）
class XbContactPage extends ConsumerWidget {
  const XbContactPage({super.key});

  Future<void> _openCrisp(BuildContext context, WidgetRef ref) async {
    final authState = ref.read(xboardUserProvider);
    final userInfo = ref.read(userInfoProvider);
    final email = authState.email;

    String? nickName;
    final meta = userInfo?.metadata;
    if (meta != null) {
      nickName =
          (meta['username'] ?? meta['nickname'] ?? meta['name'])?.toString();
    }
    if ((nickName == null || nickName.isEmpty) &&
        email != null &&
        email.contains('@')) {
      nickName = email.split('@').first;
    }

    final available = await CrispService.isAvailable;
    if (!context.mounted) return;
    if (!available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.xb(
              '在线客服暂不可用，请先提交工单', 'Live chat unavailable, submit a ticket')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    await CrispService.openChat(email: email, nickName: nickName);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(xbThemeTickProvider);
    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('联系客服', 'Contact support')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbNotice(
                  text: context.xb(
                    '工单适合需要留痕、跟进处理进度的问题；在线客服适合当场就能问清的小问题。',
                    'Tickets are best for issues that need a record and follow-up. Live chat suits quick questions.',
                  ),
                  icon: Icons.support_agent_rounded,
                ),
                const SizedBox(height: 16),
                XbCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      XbRow(
                        icon: Icons.confirmation_number_rounded,
                        colorA: const Color(0xFFC084FC),
                        colorB: const Color(0xFF7C3AED),
                        title: context.xb('我的工单', 'My tickets'),
                        subtitle: context.xb('提交问题、查看处理进度与回复',
                            'Submit issues and track replies'),
                        onTap: () => context.push('/ticket'),
                      ),
                      _divider(),
                      XbRow(
                        icon: Icons.forum_rounded,
                        colorA: const Color(0xFF2DD4BF),
                        colorB: const Color(0xFF0D9488),
                        title: context.xb('在线客服', 'Live chat'),
                        subtitle: context.xb(
                            '和客服在线沟通，即时回复', 'Chat with support in real time'),
                        onTap: () => _openCrisp(context, ref),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  context.xb(
                    '客服在线时间以外，建议优先提交工单，我们会在看到后按顺序处理。',
                    'Outside support hours, submit a ticket and we will handle it in order.',
                  ),
                  style: TextStyle(
                      fontSize: 11, height: 1.5, color: XbColors.textDim),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Divider(
        height: 1,
        thickness: 1,
        indent: 62,
        color: XbColors.outline,
      );
}
