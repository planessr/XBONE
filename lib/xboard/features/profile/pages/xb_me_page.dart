import 'package:fl_clash/xboard/features/subscription/providers/xboard_subscription_provider.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/models/models.dart' as fl_models;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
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
    ref.watch(xbThemeTickProvider);
    final userInfo = ref.watch(userInfoProvider);
    final subscriptionInfo = ref.watch(subscriptionInfoProvider);
    final currentProfile = ref.watch(currentProfileProvider);

    final email = userInfo?.email ?? userState.email ?? '';
    final fl_models.SubscriptionInfo? profileSub =
        currentProfile?.subscriptionInfo;
    // 真实用量来自订阅头（profile-subscription-userinfo），面板用户对象的流量字段常为 0
    final subUsed = (profileSub?.upload ?? 0) + (profileSub?.download ?? 0);
    final userUsed =
        (userInfo?.uploadedBytes ?? 0) + (userInfo?.downloadedBytes ?? 0);
    final used = subUsed > userUsed ? subUsed : userUsed;
    final total = (profileSub?.total ?? 0) > 0
        ? profileSub!.total
        : (userInfo?.transferLimit ?? subscriptionInfo?.transferLimit ?? 0);
    final left = total > used ? total - used : 0;
    final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;
    final expiredAt = userInfo?.expiredAt ?? subscriptionInfo?.expiredAt;

    final commission =
        ((userInfo?.commissionBalanceInCents ?? 0) / 100).toStringAsFixed(2);
    final balance = ((userInfo?.balanceInCents ?? 0) / 100).toStringAsFixed(2);

    return Scaffold(
      backgroundColor: XbColors.bg,
      body: Container(
        decoration: BoxDecoration(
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
                  Text(context.xb('我的', 'Me'), style: XbText.h1),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => context.push('/settings'),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: XbDeco.pill(),
                      child: Icon(Icons.settings_outlined,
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
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: XbColors.onCard),
                          ),
                        ),
                        Text(context.xb('账号', 'Account'),
                            style: TextStyle(
                                fontSize: 11.5, color: XbColors.onCardSub)),
                        Icon(Icons.chevron_right_rounded,
                            size: 18, color: XbColors.onCardSub),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(context.xb('剩余流量', 'Data left'),
                            style: TextStyle(
                                fontSize: 11, color: XbColors.textSub)),
                        const Spacer(),
                        Text(
                          '${_fmt(left)} / ${_fmt(total)}',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: XbColors.onCard),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        backgroundColor:
                            XbColors.onCard.withValues(alpha: 0.16),
                        valueColor: AlwaysStoppedAnimation(XbColors.ok),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Icon(Icons.event_outlined,
                            size: 13, color: XbColors.textSub),
                        const SizedBox(width: 5),
                        Text(
                          expiredAt == null
                              ? context.xb('长期有效', 'Lifetime')
                              : '${context.xb('有效期至', 'Expires')} ${expiredAt.toString().split(' ').first}',
                          style: TextStyle(
                              fontSize: 10.5, color: XbColors.textSub),
                        ),
                        const Spacer(),
                        if (profileSub != null)
                          Text(
                            '${context.xb('本次', 'This time')} ${_fmt(profileSub.upload + profileSub.download)}',
                            style: TextStyle(
                                fontSize: 10.5, color: XbColors.textSub),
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
                              style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: XbColors.warn)),
                          const SizedBox(height: 4),
                          Text(context.xb('佣金', 'Commission'),
                              style: XbText.tiny),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 30, color: XbColors.outline),
                    Expanded(
                      child: Column(
                        children: [
                          Text('¥$balance',
                              style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: XbColors.text)),
                          const SizedBox(height: 4),
                          Text(context.xb('余额', 'Balance'), style: XbText.tiny),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              XbSectionTitle(context.xb('我的服务', 'My services')),
              XbCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    XbRow(
                      icon: Icons.receipt_long_rounded,
                      colorA: const Color(0xFFFFB020),
                      colorB: const Color(0xFFF97316),
                      title: context.xb('订单', 'Orders'),
                      subtitle: context.xb('购买记录与待付款', 'Purchases and unpaid'),
                      onTap: () => context.push('/orders'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.donut_large_rounded,
                      colorA: const Color(0xFF4FA8FF),
                      colorB: const Color(0xFF2563EB),
                      title: context.xb('用量', 'Usage'),
                      subtitle:
                          context.xb('每日流量与速率', 'Daily traffic and speed'),
                      onTap: () => context.push('/traffic'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.card_giftcard_rounded,
                      colorA: const Color(0xFFC084FC),
                      colorB: const Color(0xFF7C3AED),
                      title: context.xb('邀请好友', 'Invite friends'),
                      subtitle:
                          context.xb('邀请好友赚佣金', 'Earn commission by inviting'),
                      onTap: () => context.push('/invite'),
                    ),
                  ],
                ),
              ),
              XbSectionTitle(context.xb('帮助与支持', 'Help & support')),
              XbCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    XbRow(
                      icon: Icons.campaign_rounded,
                      colorA: const Color(0xFFFFB020),
                      colorB: const Color(0xFFF97316),
                      title: context.xb('公告', 'Announcements'),
                      subtitle: context.xb('动态与服务更新', 'News and updates'),
                      onTap: () => context.push('/notice'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.headset_mic_rounded,
                      colorA: const Color(0xFF2DD4BF),
                      colorB: const Color(0xFF0D9488),
                      title: context.xb('帮助中心', 'Help center'),
                      subtitle: context.xb('使用指南与常见问题', 'Guides and FAQ'),
                      onTap: () => context.push('/help'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.forum_rounded,
                      colorA: const Color(0xFFC084FC),
                      colorB: const Color(0xFF7C3AED),
                      title: context.xb('联系客服', 'Contact support'),
                      subtitle: context.xb('工单或在线客服', 'Ticket or live chat'),
                      onTap: () => context.push('/contact'),
                    ),
                    _divider(),
                    XbRow(
                      icon: Icons.bug_report_rounded,
                      colorA: const Color(0xFF4FA8FF),
                      colorB: const Color(0xFF2563EB),
                      title: context.xb('报告问题', 'Report a problem'),
                      subtitle: context.xb('反馈使用中的故障', 'Send feedback'),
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
        color: XbColors.outline,
      );
}
