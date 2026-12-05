import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/features/invite/providers/invite_provider.dart';
import 'package:fl_clash/xboard/features/invite/widgets/error_card.dart';
import 'package:fl_clash/xboard/features/invite/widgets/invite_rules_card.dart';
import 'package:fl_clash/xboard/features/invite/widgets/invite_qr_card.dart';
import 'package:fl_clash/xboard/features/invite/widgets/invite_stats_card.dart';
import 'package:fl_clash/xboard/features/invite/widgets/wallet_details_card.dart';
import 'package:fl_clash/xboard/features/invite/widgets/commission_history_card.dart';

/// 邀请返利独立页面：承接邀请规则、二维码、统计、钱包与佣金明细。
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
      final inviteState = ref.read(inviteProvider);
      if (!inviteState.hasInviteData || inviteState.inviteData!.codes.isEmpty) {
        await ref.read(inviteProvider.notifier).generateInviteCode();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('邀请返利'),
      ),
      body: Consumer(
        builder: (_, ref, __) {
          return RefreshIndicator(
            onRefresh: () => ref.read(inviteProvider.notifier).refresh(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  ErrorCard(),
                  SizedBox(height: 16),
                  InviteRulesCard(),
                  SizedBox(height: 16),
                  InviteQrCard(),
                  SizedBox(height: 16),
                  InviteStatsCard(),
                  SizedBox(height: 16),
                  WalletDetailsCard(),
                  SizedBox(height: 16),
                  CommissionHistoryCard(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
