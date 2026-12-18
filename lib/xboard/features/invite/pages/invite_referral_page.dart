import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fl_clash/xboard/features/invite/dialogs/commission_history_dialog.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/transfer_dialog.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/withdraw_dialog.dart';
import 'package:fl_clash/xboard/features/invite/providers/invite_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 邀请好友页（复刻 Invite Friends）：可用佣金、四项统计、邀请码
class InviteReferralPage extends ConsumerStatefulWidget {
  const InviteReferralPage({super.key});

  @override
  ConsumerState<InviteReferralPage> createState() => _InviteReferralPageState();
}

class _InviteReferralPageState extends ConsumerState<InviteReferralPage> {
  bool _hasInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_hasInitialized) return;
      _hasInitialized = true;
      await ref.read(inviteProvider.notifier).refresh();
      final s = ref.read(inviteProvider);
      if (!s.hasInviteData || (s.inviteData?.codes.isEmpty ?? true)) {
        await ref.read(inviteProvider.notifier).generateInviteCode();
      }
    });
  }

  void _showTransfer() =>
      showDialog(context: context, builder: (_) => const TransferDialog());

  void _showWithdraw() =>
      showDialog(context: context, builder: (_) => const WithdrawDialog());

  void _showHistory() => showDialog(
      context: context, builder: (_) => const CommissionHistoryDialog());

  Future<void> _newCode() async {
    await ref.read(inviteProvider.notifier).generateInviteCode();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: XbColors.cardSoft,
        content: Text(context.xb('已生成新的邀请码', 'New invite code created')),
      ),
    );
  }

  void _copy(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: XbColors.cardSoft,
        content: Text(context.xb('邀请码已复制：$code', 'Invite code copied: $code')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inviteProvider);
    final stats = state.inviteData?.stats;
    final codes = state.inviteData?.codes ?? const [];
    final available = stats?.availableCommission ?? 0;

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('邀请好友', 'Invite Friends')),
          Expanded(
            child: RefreshIndicator(
              color: XbColors.brandSoft,
              backgroundColor: XbColors.card,
              onRefresh: () => ref.read(inviteProvider.notifier).refresh(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                children: [
                  Text(
                    context.xb(
                        '邀请好友，赚取佣金', 'Invite friends and earn commission'),
                    style: const TextStyle(
                        fontSize: 12.5, color: XbColors.textSub),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3B5BFF), Color(0xFF7B4DFF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF4B54FF).withValues(alpha: 0.35),
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.account_balance_wallet_rounded,
                                size: 15, color: Colors.white),
                            const SizedBox(width: 7),
                            Text(
                              context.xb('可用佣金', 'Available commission'),
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.white),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '¥${available.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.xb('把佣金转入余额即可购买套餐',
                              'Move commission to your balance to buy plans'),
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFFD8DEFF)),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: XbSoftButton(
                                label: context.xb('转入余额', 'Move to balance'),
                                icon: Icons.swap_horiz_rounded,
                                height: 42,
                                onTap: _showTransfer,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: XbSoftButton(
                                label: context.xb('提现', 'Withdraw'),
                                icon: Icons.account_balance_rounded,
                                height: 42,
                                onTap: _showWithdraw,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: XbStatTile(
                          icon: Icons.group_rounded,
                          colorA: const Color(0xFF4FA8FF),
                          colorB: const Color(0xFF2563EB),
                          label: context.xb('已邀请', 'Invited'),
                          value: '${stats?.invitedCount ?? 0}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: XbStatTile(
                          icon: Icons.hourglass_bottom_rounded,
                          colorA: const Color(0xFFFFB020),
                          colorB: const Color(0xFFF97316),
                          label: context.xb('待结算', 'Pending'),
                          value:
                              '¥${(stats?.pendingCommission ?? 0).toStringAsFixed(2)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: XbStatTile(
                          icon: Icons.savings_rounded,
                          colorA: const Color(0xFF2DD4BF),
                          colorB: const Color(0xFF0D9488),
                          label: context.xb('累计收益', 'Total earned'),
                          value:
                              '¥${(stats?.totalCommission ?? 0).toStringAsFixed(2)}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: XbStatTile(
                          icon: Icons.percent_rounded,
                          colorA: const Color(0xFFE879F9),
                          colorB: const Color(0xFF9333EA),
                          label: context.xb('比例', 'Rate'),
                          value:
                              '${((stats?.commissionRate ?? 0) * 100).round()}%',
                        ),
                      ),
                    ],
                  ),
                  XbSectionTitle(
                    context.xb('我的邀请码', 'My invite codes'),
                    trailing: GestureDetector(
                      onTap: state.isGenerating ? null : _newCode,
                      child: Row(
                        children: [
                          const Icon(Icons.add_rounded,
                              size: 15, color: XbColors.brandSoft),
                          const SizedBox(width: 3),
                          Text(
                            state.isGenerating
                                ? context.xb('生成中', 'Creating')
                                : context.xb('新建邀请码', 'New code'),
                            style: const TextStyle(
                                fontSize: 12, color: XbColors.brandSoft),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (codes.isEmpty)
                    XbCard(
                      padding: const EdgeInsets.symmetric(vertical: 30),
                      child: Column(
                        children: [
                          const Icon(Icons.card_giftcard_rounded,
                              size: 34, color: XbColors.textDim),
                          const SizedBox(height: 12),
                          Text(context.xb('暂无邀请码', 'No invite codes yet'),
                              style: const TextStyle(
                                  fontSize: 13, color: XbColors.textSub)),
                        ],
                      ),
                    )
                  else
                    XbCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (var i = 0; i < codes.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: Colors.white.withValues(alpha: 0.05),
                              ),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 12, 10, 12),
                              child: Row(
                                children: [
                                  Text(
                                    codes[i].code,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.6,
                                      color: XbColors.text,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: (codes[i].status == 0
                                              ? XbColors.ok
                                              : XbColors.textDim)
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      codes[i].status == 0
                                          ? context.xb('可用', 'Available')
                                          : context.xb('已使用', 'Used'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: codes[i].status == 0
                                            ? XbColors.ok
                                            : XbColors.textDim,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  GestureDetector(
                                    onTap: () => _copy(codes[i].code),
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(Icons.copy_rounded,
                                          size: 17, color: XbColors.textSub),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: _showHistory,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.receipt_long_rounded,
                              size: 15, color: XbColors.brandSoft),
                          const SizedBox(width: 6),
                          Text(
                            context.xb('查看佣金明细', 'View commission history'),
                            style: const TextStyle(
                                fontSize: 12.5, color: XbColors.brandSoft),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
