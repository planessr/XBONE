import 'package:fl_clash/xboard/features/subscription/providers/xboard_subscription_provider.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/models/models.dart' as fl_models;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 我的页（复刻稿：用户卡 + 佣金/余额 + 我的服务 + 帮助与支持）
class XbMePage extends ConsumerWidget {
  const XbMePage({super.key});

  String _fmt(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var v = bytes.toDouble();
    var i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v.toStringAsFixed(v >= 100 ? 0 : 2)} ${units[i]}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userState = ref.watch(xboardUserProvider);
    final userInfo = ref.watch(userInfoProvider);
    final subscriptionInfo = ref.watch(subscriptionInfoProvider);
    final currentProfile = ref.watch(currentProfileProvider);

    final email = userInfo?.email ?? userState.email ?? '';
    final total =
        userInfo?.transferLimit ?? subscriptionInfo?.transferLimit ?? 0;
    final used =
        (userInfo?.uploadedBytes ?? 0) + (userInfo?.downloadedBytes ?? 0);
    final left = total > used ? total - used : 0;
    final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;
    final expiredAt = userInfo?.expiredAt ?? subscriptionInfo?.expiredAt;
    final fl_models.SubscriptionInfo? profileSub =
        currentProfile?.subscriptionInfo;

    final commission =
        ((userInfo?.commissionBalanceInCents ?? 0) / 100).toStringAsFixed(2);
    final balance = ((userInfo?.balanceInCents ?? 0) / 100).toStringAsFixed(2);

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
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              Row(
                children: [
                  const Text('我的', style: XbText.h1),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => context.push('/settings'),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: XbDeco.pill(),
                      child: const Icon(Icons.settings_outlined,
                          size: 19, color: XbColors.text),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              XbCard(
                padding: const EdgeInsets.all(15),
                gradient: XbColors.cardGradient,
                onTap: () => context.push('/account'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: XbDeco.icon(
                              const Color(0xFF8C93FF), const Color(0xFF5B4BD6),
                              radius: 13),
                          child: const Icon(Icons.person_rounded,
                              size: 22, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white),
                          ),
                        ),
                        const Text('账号',
                            style: TextStyle(
                                fontSize: 11.5, color: Color(0xFFC6CDF0))),
                        const Icon(Icons.chevron_right_rounded,
                            size: 18, color: Color(0xFFC6CDF0)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Text('剩余流量',
                            style: TextStyle(
                                fontSize: 11, color: Color(0xFFB9C3E6))),
                        const Spacer(),
                        Text(
                          '${_fmt(left)} / ${_fmt(total)}',
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        valueColor: const AlwaysStoppedAnimation(XbColors.ok),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        const Icon(Icons.event_outlined,
                            size: 13, color: Color(0xFFB9C3E6)),
                        const SizedBox(width: 5),
                        Text(
                          expiredAt == null
                              ? '长期有效'
                              : '有效期至 ${expiredAt.toString().split(' ').first}',
                          style: const TextStyle(
                              fontSize: 10.5, color: Color(0xFFB9C3E6)),
                        ),
                        const Spacer(),
                        if (profileSub != null)
                          Text(
                            '本次 ${_fmt(profileSub.upload + profileSub.download)}',
                            style: const TextStyle(
                                fontSize: 10.5, color: Color(0xFFB9C3E6)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              XbCard(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Text('¥$commission',
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: XbColors.warn)),
                          const SizedBox(height: 4),
                          const Text('佣金', style: XbText.tiny),
                        ],
                      ),
                    ),
                    Container(
                        width: 1,
                        height: 30,
                        color: Colors.white.withValues(alpha: 0.07)),
                    Expanded(
                      child: Column(
                        children: [
                          Text('¥$balance',
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: XbColors.text)),
                          const SizedBox(height: 4),
                          const Text('余额', style: XbText.tiny),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const XbSectionTitle('我的服务'),
              XbCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    XbRow(
                      icon: Icons.receipt_long_rounded,
                      colorA: const Color(0xFFFFB020),
                      colorB: const Color(0xFFF97316),
                      title: '订单',
                      subtitle: '购买记录与待付款',
                      onTap: () => context.push('/orders'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.donut_large_rounded,
                      colorA: const Color(0xFF4FA8FF),
                      colorB: const Color(0xFF2563EB),
                      title: '用量',
                      subtitle: '每日流量与速率',
                      onTap: () => context.push('/traffic'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.card_giftcard_rounded,
                      colorA: const Color(0xFFC084FC),
                      colorB: const Color(0xFF7C3AED),
                      title: '邀请好友',
                      subtitle: '邀请好友赚佣金',
                      onTap: () => context.push('/invite'),
                    ),
                  ],
                ),
              ),
              const XbSectionTitle('网络设置'),
              XbCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    XbRow(
                      icon: Icons.power_settings_new_rounded,
                      colorA: const Color(0xFF4FA8FF),
                      colorB: const Color(0xFF2563EB),
                      title: '连接模式',
                      subtitle: '本地端口 / 系统代理 / VPN',
                      onTap: () => context.push('/connection-mode'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.route_rounded,
                      colorA: const Color(0xFF2DD4BF),
                      colorB: const Color(0xFF0D9488),
                      title: '路由规则',
                      subtitle: '分流、绕过局域网、直连域名',
                      onTap: () => context.push('/routing'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.dns_rounded,
                      colorA: const Color(0xFFC084FC),
                      colorB: const Color(0xFF7C3AED),
                      title: 'DNS 设置',
                      subtitle: '远程 / 直连 DNS、Fake-IP',
                      onTap: () => context.push('/dns'),
                    ),
                  ],
                ),
              ),
              const XbSectionTitle('帮助与支持'),
              XbCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    XbRow(
                      icon: Icons.campaign_rounded,
                      colorA: const Color(0xFFFFB020),
                      colorB: const Color(0xFFF97316),
                      title: '公告',
                      subtitle: '动态与服务更新',
                      onTap: () => context.push('/notice'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.headset_mic_rounded,
                      colorA: const Color(0xFF2DD4BF),
                      colorB: const Color(0xFF0D9488),
                      title: '帮助中心',
                      subtitle: '使用指南与常见问题',
                      onTap: () => context.push('/help'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.forum_rounded,
                      colorA: const Color(0xFFC084FC),
                      colorB: const Color(0xFF7C3AED),
                      title: '联系客服',
                      subtitle: '提交工单，人工跟进',
                      onTap: () => context.push('/ticket'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.bug_report_rounded,
                      colorA: const Color(0xFF4FA8FF),
                      colorB: const Color(0xFF2563EB),
                      title: '报告问题',
                      subtitle: '反馈使用中的故障',
                      onTap: () => context.push('/feedback'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _divider() => Divider(
        height: 1,
        thickness: 1,
        color: Colors.white.withValues(alpha: 0.05),
      );
}
