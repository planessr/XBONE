import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';
import 'package:fl_clash/xboard/features/auth/pages/forgot_password_page.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/logout_dialog.dart';
import 'package:fl_clash/xboard/features/subscription/providers/xboard_subscription_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 账号页（我的 → 账号 / 齿轮）
class XbAccountPage extends ConsumerWidget {
  const XbAccountPage({super.key});

  String _date(DateTime? t) {
    if (t == null) return '-';
    final local = t.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(xbThemeTickProvider);
    final userInfo = ref.watch(userInfoProvider);
    final authState = ref.watch(xboardUserProvider);

    final email = userInfo?.email ?? authState.email ?? '';
    final balance = ((userInfo?.balanceInCents ?? 0) / 100).toStringAsFixed(2);
    final commission =
        ((userInfo?.commissionBalanceInCents ?? 0) / 100).toStringAsFixed(2);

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 18, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back_ios_new_rounded,
                          size: 18, color: XbColors.text),
                    ),
                    Text(context.xb('账号', 'Account'), style: XbText.h1),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    XbCard(
                      padding: const EdgeInsets.all(16),
                      gradient: XbColors.cardGradient,
                      child: Column(
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: XbDeco.icon(const Color(0xFF8C93FF),
                                const Color(0xFF5B4BD6),
                                radius: 20),
                            child: const Icon(Icons.person_rounded,
                                size: 32, color: Colors.white),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            email,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: XbColors.onCard),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${context.xb('加入于', 'Joined')} ${_date(userInfo?.createdAt)}',
                            style: TextStyle(
                                fontSize: 11, color: XbColors.textSub),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${context.xb('上次登录', 'Last login')} ${_date(userInfo?.lastLoginAt)}',
                            style: TextStyle(
                                fontSize: 11, color: XbColors.textSub),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _pill(context.xb('余额', 'Balance'),
                                    '¥$balance', XbColors.ok),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _pill(context.xb('佣金', 'Commission'),
                                    '¥$commission', XbColors.warn),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    XbSectionTitle(context.xb('账号安全', 'Account security')),
                    XbCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          XbRow(
                            icon: Icons.lock_reset_rounded,
                            colorA: const Color(0xFF4FA8FF),
                            colorB: const Color(0xFF2563EB),
                            title: context.xb('修改密码', 'Change password'),
                            subtitle: context.xb('通过邮箱验证重置', 'Reset via email'),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ForgotPasswordPage(),
                              ),
                            ),
                          ),
                          _divider(),
                          XbRow(
                            icon: Icons.sync_rounded,
                            colorA: const Color(0xFF2DD4BF),
                            colorB: const Color(0xFF0D9488),
                            title: context.xb('重置订阅', 'Reset subscription'),
                            subtitle: context.xb(
                                '重新拉取节点与流量信息', 'Reload servers and traffic'),
                            onTap: () async {
                              await ref
                                  .read(xboardSubscriptionProvider.notifier)
                                  .refreshPlans();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(context.xb(
                                        '订阅已刷新', 'Subscription refreshed')),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    XbSectionTitle(context.xb('邮件提醒', 'Email alerts')),
                    XbCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          XbRow(
                            icon: Icons.event_available_rounded,
                            colorA: const Color(0xFF8C93FF),
                            colorB: const Color(0xFF5B4BD6),
                            title: context.xb('到期提醒', 'Expiry reminder'),
                            subtitle: context.xb('套餐到期前通过邮件通知我',
                                'Email me before the plan expires'),
                            showArrow: false,
                            trailing: XbSwitch(
                              value: userInfo?.remindExpire ?? true,
                              onChanged: (v) =>
                                  _toggleRemind(ref, expire: true, value: v),
                            ),
                          ),
                          _divider(),
                          XbRow(
                            icon: Icons.data_usage_rounded,
                            colorA: const Color(0xFF4FA8FF),
                            colorB: const Color(0xFF2563EB),
                            title: context.xb('流量提醒', 'Traffic reminder'),
                            subtitle: context.xb('流量快用完时通过邮件通知我',
                                'Email me when traffic is running low'),
                            showArrow: false,
                            trailing: XbSwitch(
                              value: userInfo?.remindTraffic ?? true,
                              onChanged: (v) =>
                                  _toggleRemind(ref, expire: false, value: v),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    GestureDetector(
                      onTap: () => showDialog(
                        context: context,
                        builder: (_) => const LogoutDialog(),
                      ),
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: XbColors.danger.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                              color: XbColors.danger.withValues(alpha: 0.35)),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          context.xb('退出登录', 'Sign out'),
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: XbColors.danger),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleRemind(
    WidgetRef ref, {
    required bool expire,
    required bool value,
  }) async {
    try {
      final sdk = await ref.read(xboardSdkProvider.future);
      final ok = await sdk.user.updateUserInfo({
        expire ? 'remind_expire' : 'remind_traffic': value ? 1 : 0,
      });
      if (!ok) return;
      ref.read(userInfoProvider.notifier).update(
            (u) => u == null
                ? u
                : u.copyWith(
                    remindExpire: expire ? value : u.remindExpire,
                    remindTraffic: expire ? u.remindTraffic : value,
                  ),
          );
    } catch (_) {}
  }

  Widget _pill(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(fontSize: 10, color: XbColors.textSub)),
        ],
      ),
    );
  }

  Widget _divider() => Divider(
        height: 1,
        thickness: 1,
        color: XbColors.outline,
      );
}
