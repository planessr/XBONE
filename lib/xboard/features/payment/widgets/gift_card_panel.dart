import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';
import 'package:fl_clash/xboard/core/core.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/subscription/providers/xboard_subscription_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

final _logger = FileLogger('gift_card_panel.dart');

/// 商店标题旁的小入口胶囊：点开礼品卡兑换浮层。
class GiftCardEntryChip extends StatelessWidget {
  const GiftCardEntryChip({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showGiftCardPanel(context),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: XbColors.cardSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: XbColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.card_giftcard_rounded, size: 15, color: XbColors.brandSoft),
            const SizedBox(width: 5),
            Text(
              context.xb('礼品卡兑换', 'Gift card'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: XbColors.textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 从左上角呼下的礼品卡兑换浮层。
Future<void> showGiftCardPanel(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'gift-card',
    barrierColor: Colors.black.withValues(alpha: XbColors.isLight ? 0.28 : 0.5),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) => const _GiftCardPanel(),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      final t = curved.value;
      return Opacity(
        opacity: t,
        child: Transform.scale(
          scale: 0.92 + 0.08 * t,
          alignment: Alignment.topLeft,
          child: Transform.translate(
            offset: Offset(0, -26 * (1 - t)),
            child: child,
          ),
        ),
      );
    },
  );
}

/// 兑换码查询结果
class _CodeInfo {
  final String name;
  final String typeName;
  final String description;
  final String statusName;
  final int usageCount;
  final int maxUsage;
  final String? expiresAt;
  final Map<String, dynamic> rewards;
  final Map<String, dynamic>? planInfo;
  final bool canRedeem;
  final String? reason;

  _CodeInfo({
    required this.name,
    required this.typeName,
    required this.description,
    required this.statusName,
    required this.usageCount,
    required this.maxUsage,
    required this.expiresAt,
    required this.rewards,
    required this.planInfo,
    required this.canRedeem,
    required this.reason,
  });

  factory _CodeInfo.fromJson(Map<String, dynamic> json) {
    final info = (json['code_info'] as Map?)?.cast<String, dynamic>() ?? {};
    final template = (info['template'] as Map?)?.cast<String, dynamic>() ?? {};
    final preview = (json['reward_preview'] as Map?)?.cast<String, dynamic>() ?? {};
    return _CodeInfo(
      name: '${template['name'] ?? ''}',
      typeName: '${template['type_name'] ?? ''}',
      description: '${template['description'] ?? ''}',
      statusName: '${info['status_name'] ?? ''}',
      usageCount: (info['usage_count'] as num?)?.toInt() ?? 0,
      maxUsage: (info['max_usage'] as num?)?.toInt() ?? 0,
      expiresAt: info['expires_at']?.toString(),
      rewards: preview,
      planInfo: (info['plan_info'] as Map?)?.cast<String, dynamic>(),
      canRedeem: json['can_redeem'] == true,
      reason: json['reason']?.toString(),
    );
  }
}

class _GiftCardPanel extends ConsumerStatefulWidget {
  const _GiftCardPanel();

  @override
  ConsumerState<_GiftCardPanel> createState() => _GiftCardPanelState();
}

class _GiftCardPanelState extends ConsumerState<_GiftCardPanel> {
  final _controller = TextEditingController();
  bool _checking = false;
  bool _redeeming = false;
  String? _error;
  _CodeInfo? _info;
  Map<String, dynamic>? _redeemed;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _code => _controller.text.trim().toUpperCase();

  String _humanError(Object e) {
    final text = e.toString();
    // XBoardException 的 toString 会带 "ApiException: xxx"
    for (final prefix in ['ApiException: ', 'AuthException: ', 'NetworkException: ']) {
      if (text.contains(prefix)) {
        return text.substring(text.indexOf(prefix) + prefix.length);
      }
    }
    return text;
  }

  Future<void> _check() async {
    final code = _code;
    if (code.isEmpty) {
      setState(() => _error = context.xb('请输入兑换码', 'Enter a code first'));
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
      _info = null;
      _redeemed = null;
    });
    _logger.info('[礼品卡] 查询兑换码');
    try {
      final sdk = await ref.read(xboardSdkProvider.future);
      final res = await sdk.httpService
          .postRequest('/api/v1/user/gift-card/check', {'code': code});
      final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? {};
      if (!mounted) return;
      setState(() => _info = _CodeInfo.fromJson(data));
      _logger.info('[礼品卡] 查询成功: ${_info?.name}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _humanError(e));
      _logger.error('[礼品卡] 查询失败', e);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _redeem() async {
    final code = _code;
    if (code.isEmpty || _info == null) return;
    setState(() {
      _redeeming = true;
      _error = null;
    });
    _logger.info('[礼品卡] 提交兑换');
    try {
      final sdk = await ref.read(xboardSdkProvider.future);
      final res = await sdk.httpService
          .postRequest('/api/v1/user/gift-card/redeem', {'code': code});
      final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? {};
      if (!mounted) return;
      setState(() {
        _redeemed = data;
        _info = null;
      });
      // 余额 / 流量 / 套餐都可能变了，刷新首页与商店数据
      ref.invalidate(xboardUserProvider);
      ref.invalidate(xboardSubscriptionProvider);
      _logger.info('[礼品卡] 兑换成功');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _humanError(e));
      _logger.error('[礼品卡] 兑换失败', e);
    } finally {
      if (mounted) setState(() => _redeeming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final maxHeight = size.height * 0.72;
    final top = MediaQuery.paddingOf(context).top + 8;

    return Padding(
      padding: EdgeInsets.only(top: top, left: 14, right: 14),
      child: Align(
        alignment: Alignment.topLeft,
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: size.width > 768 ? 380 : size.width - 28,
            constraints: BoxConstraints(maxHeight: maxHeight),
            decoration: BoxDecoration(
              color: XbColors.isLight ? Colors.white : XbColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: XbColors.line),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(context),
                  const SizedBox(height: 14),
                  if (_redeemed != null)
                    _successView(context)
                  else ...[
                    _codeInput(context),
                    const SizedBox(height: 10),
                    XbPrimaryButton(
                      label: _checking
                          ? context.xb('查询中…', 'Checking…')
                          : context.xb('查询兑换码', 'Check code'),
                      height: 42,
                      onTap: _checking ? null : _check,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      _errorBox(_error!),
                    ],
                    if (_info != null) ...[
                      const SizedBox(height: 14),
                      _infoView(context, _info!),
                      if (_info!.canRedeem) ...[
                        const SizedBox(height: 12),
                        XbPrimaryButton(
                          label: _redeeming
                              ? context.xb('兑换中…', 'Redeeming…')
                              : context.xb('确认兑换', 'Confirm redeem'),
                          height: 44,
                          onTap: _redeeming ? null : _redeem,
                        ),
                      ],
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: XbDeco.icon(const Color(0xFF8C93FF), const Color(0xFF5B4BD6)),
          child: const Icon(Icons.card_giftcard_rounded, size: 17, color: Colors.white),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            context.xb('礼品卡兑换', 'Redeem gift card'),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: XbColors.text,
            ),
          ),
        ),
        GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: XbColors.cardSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.close_rounded, size: 16, color: XbColors.textSub),
          ),
        ),
      ],
    );
  }

  Widget _codeInput(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: XbColors.cardSoft,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: XbColors.line),
      ),
      child: TextField(
        controller: _controller,
        textCapitalization: TextCapitalization.characters,
        keyboardType: TextInputType.visiblePassword,
        autocorrect: false,
        inputFormatters: [
          FilteringTextInputFormatter.deny(RegExp(r'\s')),
          LengthLimitingTextInputFormatter(64),
        ],
        onSubmitted: (_) => _check(),
        onChanged: (_) {
          if (_error != null || _info != null) {
            setState(() {
              _error = null;
              _info = null;
            });
          }
        },
        style: TextStyle(
          fontSize: 14,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w600,
          color: XbColors.text,
        ),
        cursorColor: XbColors.brandSoft,
        decoration: InputDecoration(
          hintText: context.xb('输入兑换码', 'Enter redemption code'),
          hintStyle: TextStyle(
            fontSize: 12.5,
            letterSpacing: 0,
            fontWeight: FontWeight.w400,
            color: XbColors.textDim,
          ),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
        ),
      ),
    );
  }

  Widget _errorBox(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: XbColors.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 15, color: XbColors.danger),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: XbColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoView(BuildContext context, _CodeInfo info) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
      decoration: BoxDecoration(
        color: XbColors.cardSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: XbColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  info.name.isEmpty ? context.xb('礼品卡', 'Gift card') : info.name,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: XbColors.text,
                  ),
                ),
              ),
              if (info.typeName.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: XbColors.brand.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    info.typeName,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: XbColors.brandSoft,
                    ),
                  ),
                ),
            ],
          ),
          if (info.description.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              info.description,
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: XbColors.textDim,
              ),
            ),
          ],
          const SizedBox(height: 10),
          ..._rewardLines(context, info),
          const SizedBox(height: 10),
          Row(
            children: [
              _metaText(
                info.statusName.isEmpty
                    ? context.xb('状态未知', 'Unknown status')
                    : info.statusName,
                color: info.canRedeem ? XbColors.ok : XbColors.warn,
              ),
              const SizedBox(width: 10),
              if (info.maxUsage > 0)
                _metaText(
                  context.xb(
                    '已用 ${info.usageCount}/${info.maxUsage}',
                    '${info.usageCount}/${info.maxUsage} used',
                  ),
                ),
            ],
          ),
          if (!info.canRedeem) ...[
            const SizedBox(height: 9),
            _errorBox(info.reason ??
                context.xb('当前账号不满足兑换条件', 'Your account cannot redeem this')),
          ],
        ],
      ),
    );
  }

  List<Widget> _rewardLines(BuildContext context, _CodeInfo info) {
    final lines = <Widget>[];
    final r = info.rewards;

    void add(IconData icon, String text, {Color? color}) {
      lines.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Icon(icon, size: 14, color: color ?? XbColors.brandSoft),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: XbColors.text,
                ),
              ),
            ),
          ],
        ),
      ));
    }

    final balance = (r['balance'] as num?)?.toDouble() ?? 0;
    if (balance > 0) {
      add(Icons.account_balance_wallet_rounded,
          context.xb('余额 ¥${(balance / 100).toStringAsFixed(2)}',
              'Balance ¥${(balance / 100).toStringAsFixed(2)}'));
    }

    final traffic = (r['transfer_enable'] as num?)?.toDouble() ?? 0;
    if (traffic > 0) {
      add(Icons.data_usage_rounded,
          context.xb('流量 ${_formatTraffic(traffic)}', 'Traffic ${_formatTraffic(traffic)}'));
    }

    final days = (r['expire_days'] as num?)?.toInt() ?? 0;
    if (days > 0 && r['plan_id'] == null) {
      add(Icons.event_available_rounded,
          context.xb('有效期 +$days 天', 'Validity +$days days'));
    }

    if (r['plan_id'] != null) {
      final planName = '${info.planInfo?['name'] ?? r['plan_id']}';
      final validDays = (r['plan_validity_days'] as num?)?.toInt() ?? 0;
      add(Icons.workspace_premium_rounded,
          validDays > 0
              ? context.xb('套餐 $planName（$validDays 天）', 'Plan $planName ($validDays days)')
              : context.xb('套餐 $planName', 'Plan $planName'));
    }

    final devices = (r['device_limit'] as num?)?.toInt() ?? 0;
    if (devices > 0) {
      add(Icons.devices_rounded,
          context.xb('设备数 +$devices', 'Devices +$devices'));
    }

    if (r['reset_package'] == true) {
      add(Icons.restart_alt_rounded, context.xb('重置本月已用流量', 'Reset this month usage'));
    }

    if (lines.isEmpty) {
      add(Icons.redeem_rounded, context.xb('兑换后由套餐决定权益', 'Rewards depend on the plan'));
    }
    return lines;
  }

  Widget _metaText(String text, {Color? color}) {
    return Text(
      text,
      style: TextStyle(fontSize: 10.5, color: color ?? XbColors.textDim),
    );
  }

  Widget _successView(BuildContext context) {
    final data = _redeemed ?? {};
    final rewards = (data['rewards'] as Map?)?.cast<String, dynamic>() ?? {};
    final templateName = '${data['template_name'] ?? ''}';

    final lines = <String>[];
    final balance = (rewards['balance'] as num?)?.toDouble() ?? 0;
    if (balance > 0) {
      lines.add(context.xb(
        '余额 +¥${(balance / 100).toStringAsFixed(2)}',
        'Balance +¥${(balance / 100).toStringAsFixed(2)}',
      ));
    }
    final traffic = (rewards['transfer_enable'] as num?)?.toDouble() ?? 0;
    if (traffic > 0) {
      lines.add(context.xb('流量 +${_formatTraffic(traffic)}', 'Traffic +${_formatTraffic(traffic)}'));
    }
    final days = (rewards['expire_days'] as num?)?.toInt() ?? 0;
    if (days > 0 && rewards['plan_id'] == null) {
      lines.add(context.xb('有效期 +$days 天', 'Validity +$days days'));
    }
    if (rewards['plan_id'] != null) {
      final validDays = (rewards['plan_validity_days'] as num?)?.toInt() ?? 0;
      lines.add(validDays > 0
          ? context.xb('套餐已开通（$validDays 天）', 'Plan activated ($validDays days)')
          : context.xb('套餐已开通', 'Plan activated'));
    }
    final devices = (rewards['device_limit'] as num?)?.toInt() ?? 0;
    if (devices > 0) lines.add(context.xb('设备数 +$devices', 'Devices +$devices'));
    if (rewards['reset_package'] == true) {
      lines.add(context.xb('本月已用流量已重置', 'This month usage reset'));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: XbColors.ok.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_rounded, size: 20, color: XbColors.ok),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.xb('兑换成功', 'Redeemed'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: XbColors.text,
                ),
              ),
            ),
          ],
        ),
        if (templateName.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            templateName,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: XbColors.textSub,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(13, 11, 13, 6),
          decoration: BoxDecoration(
            color: XbColors.cardSoft,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: XbColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded,
                          size: 14, color: XbColors.ok),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          line,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: XbColors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (lines.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    context.xb('权益已发放到你的账号', 'Rewards added to your account'),
                    style: TextStyle(fontSize: 12, color: XbColors.textSub),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        XbPrimaryButton(
          label: context.xb('完成', 'Done'),
          height: 44,
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  String _formatTraffic(double bytes) {
    if (bytes >= 1024 * 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024 * 1024)).toStringAsFixed(2)} TB';
    }
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
    }
    return '${bytes.toStringAsFixed(0)} B';
  }
}
