import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// “我的”页面功能菜单分组卡片
class MeMenuCard extends ConsumerWidget {
  const MeMenuCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: '我的服务', colorScheme: colorScheme),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              _MenuRow(
                icon: Icons.receipt_long,
                iconColor: Colors.orange,
                title: '订单',
                subtitle: '购买记录与继续支付',
                onTap: () => context.push('/orders'),
              ),
              const _Divider(),
              _MenuRow(
                icon: Icons.bar_chart,
                iconColor: Colors.blue,
                title: '流量明细',
                subtitle: '本月每日用量与倍率记录',
                onTap: () => context.push('/traffic'),
              ),
              const _Divider(),
              _MenuRow(
                icon: Icons.card_giftcard,
                iconColor: Colors.purple,
                title: '邀请返利',
                subtitle: '邀请好友注册，获得佣金',
                trailing: const Text(
                  '赚佣金',
                  style: TextStyle(color: Colors.orange, fontSize: 13),
                ),
                onTap: () => context.push('/invite/referral'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _SectionTitle(title: '帮助与支持', colorScheme: colorScheme),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              _MenuRow(
                icon: Icons.help_outline,
                iconColor: Colors.green,
                title: '帮助中心',
                subtitle: '使用教程与常见问题',
                onTap: () => context.push('/help'),
              ),
              const _Divider(),
              _MenuRow(
                icon: Icons.confirmation_number_outlined,
                iconColor: Colors.indigo,
                title: '工单',
                subtitle: '我的工单与处理进度',
                onTap: () => context.push('/ticket'),
              ),
              const _Divider(),
              _MenuRow(
                icon: Icons.bug_report_outlined,
                iconColor: Colors.teal,
                title: '反馈 App 问题',
                subtitle: '软件闪退、显示异常等问题',
                onTap: () => context.push('/ticket/create'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final ColorScheme colorScheme;
  const _SectionTitle({required this.title, required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const _MenuRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            trailing ?? const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(left: 68),
      child: Divider(height: 1),
    );
  }
}
