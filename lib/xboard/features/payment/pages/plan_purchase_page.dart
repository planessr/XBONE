import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fl_clash/xboard/utils/xboard_notification.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart'
    show XBoardSDK, CouponModel;
import 'package:fl_clash/xboard/core/core.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/payment/providers/xboard_payment_provider.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import '../widgets/payment_waiting_overlay.dart';
import '../widgets/payment_method_selector_dialog.dart';
import '../widgets/plan_description_widget.dart';
import '../models/payment_step.dart';
import '../utils/price_calculator.dart';

// 初始化文件级日志器
final _logger = FileLogger('plan_purchase_page.dart');

/// 套餐购买页面
class PlanPurchasePage extends ConsumerStatefulWidget {
  final DomainPlan plan;
  final bool embedded; // 是否为嵌入模式（桌面端页面内切换时使用）
  final VoidCallback? onBack; // 返回回调

  const PlanPurchasePage({
    super.key,
    required this.plan,
    this.embedded = false,
    this.onBack,
  });

  @override
  ConsumerState<PlanPurchasePage> createState() => _PlanPurchasePageState();
}

class _PlanPurchasePageState extends ConsumerState<PlanPurchasePage> {
  // 周期选择
  String? _selectedPeriod;

  // 优惠券相关
  final _couponController = TextEditingController();
  bool _isCouponValidating = false;
  bool? _isCouponValid;
  String? _couponErrorMessage;
  String? _couponCode;
  int? _couponType;
  int? _couponValue;
  double? _discountAmount;
  double? _finalPrice;

  // 用户余额
  double? _userBalance;
  bool _isLoadingBalance = false;

  @override
  void initState() {
    super.initState();
    // 确保 PaymentProvider 被初始化，以便开始加载支付方式
    ref.read(xboardPaymentProvider);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final periods = _getAvailablePeriods(context);
      if (periods.isNotEmpty && _selectedPeriod == null) {
        setState(() {
          _selectedPeriod = periods.first['period'];
        });
      }
      _loadUserBalance();
    });
  }

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  // ========== 数据加载 ==========

  Future<void> _loadUserBalance() async {
    setState(() => _isLoadingBalance = true);
    try {
      // 使用 xboardUserProvider 获取用户信息
      final userInfo = ref.read(xboardUserProvider).userInfo;

      if (mounted) {
        setState(() => _userBalance = userInfo?.balanceInYuan);
      }
    } catch (e) {
      _logger.debug('[购买] 加载用户余额失败: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingBalance = false);
      }
    }
  }

  List<Map<String, dynamic>> _getAvailablePeriods(BuildContext context) {
    final List<Map<String, dynamic>> periods = [];
    final plan = widget.plan;
    final l10n = AppLocalizations.of(context);

    if (plan.monthlyPrice != null) {
      periods.add({
        'period': 'month_price',
        'label': l10n.xboardMonthlyPayment,
        'price': plan.monthlyPrice!,
        'description': l10n.xboardMonthlyRenewal,
      });
    }
    if (plan.quarterlyPrice != null) {
      periods.add({
        'period': 'quarter_price',
        'label': l10n.xboardQuarterlyPayment,
        'price': plan.quarterlyPrice!,
        'description': l10n.xboardThreeMonthCycle,
      });
    }
    if (plan.halfYearlyPrice != null) {
      periods.add({
        'period': 'half_year_price',
        'label': l10n.xboardHalfYearlyPayment,
        'price': plan.halfYearlyPrice!,
        'description': l10n.xboardSixMonthCycle,
      });
    }
    if (plan.yearlyPrice != null) {
      periods.add({
        'period': 'year_price',
        'label': l10n.xboardYearlyPayment,
        'price': plan.yearlyPrice!,
        'description': l10n.xboardTwelveMonthCycle,
      });
    }
    if (plan.twoYearPrice != null) {
      periods.add({
        'period': 'two_year_price',
        'label': l10n.xboardTwoYearPayment,
        'price': plan.twoYearPrice!,
        'description': l10n.xboardTwentyFourMonthCycle,
      });
    }
    if (plan.threeYearPrice != null) {
      periods.add({
        'period': 'three_year_price',
        'label': l10n.xboardThreeYearPayment,
        'price': plan.threeYearPrice!,
        'description': l10n.xboardThirtySixMonthCycle,
      });
    }
    if (plan.onetimePrice != null) {
      periods.add({
        'period': 'onetime_price',
        'label': l10n.xboardOneTimePayment,
        'price': plan.onetimePrice!,
        'description': l10n.xboardBuyoutPlan,
      });
    }

    return periods;
  }

  double _getCurrentPrice() {
    if (_selectedPeriod == null) return 0.0;
    final periods = _getAvailablePeriods(context);
    final selectedPeriod = periods.firstWhere(
      (period) => period['period'] == _selectedPeriod,
      orElse: () => {},
    );
    return selectedPeriod['price']?.toDouble() ?? 0.0;
  }

  // ========== 优惠券验证 ==========

  Future<void> _validateCoupon() async {
    if (_couponController.text.trim().isEmpty) {
      _clearCoupon();
      return;
    }

    setState(() {
      _isCouponValidating = true;
      _isCouponValid = null;
      _couponErrorMessage = null;
    });

    try {
      final couponCode = _couponController.text.trim();
      // TODO: 将来添加到 PaymentRepository，目前保留使用 SDK
      final couponData = await XBoardSDK.instance.order.checkCoupon(
        _couponController.text.trim(),
        widget.plan.id,
      );

      if (couponData != null && mounted) {
        _applyCoupon(couponCode, couponData);
      } else if (mounted) {
        _setCouponInvalid();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCouponValid = false;
          _couponErrorMessage =
              '${AppLocalizations.of(context).xboardValidationFailed}: ${e.toString()}';
          _clearCouponData();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isCouponValidating = false);
      }
    }
  }

  void _applyCoupon(String code, CouponModel couponData) {
    final currentPrice = _getCurrentPrice();
    final discountAmount = PriceCalculator.calculateDiscountAmount(
      currentPrice,
      couponData.type,
      couponData.value,
    );
    final finalPrice = currentPrice - discountAmount;

    setState(() {
      _isCouponValid = true;
      _couponCode = code;
      _couponType = couponData.type;
      _couponValue = couponData.value;
      _discountAmount = discountAmount;
      _finalPrice = finalPrice > 0 ? finalPrice : 0;
      _couponErrorMessage = null;
    });
  }

  void _setCouponInvalid() {
    setState(() {
      _isCouponValid = false;
      _couponErrorMessage =
          AppLocalizations.of(context).xboardInvalidOrExpiredCoupon;
      _clearCouponData();
    });
  }

  void _clearCoupon() {
    if (mounted) {
      setState(() {
        _isCouponValid = null;
        _couponErrorMessage = null;
        _clearCouponData();
      });
    }
  }

  void _clearCouponData() {
    _discountAmount = null;
    _finalPrice = null;
    _couponCode = null;
    _couponType = null;
    _couponValue = null;
  }

  void _recalculateDiscount() {
    if (_couponType == null || _couponValue == null) return;

    final currentPrice = _getCurrentPrice();
    final discountAmount = PriceCalculator.calculateDiscountAmount(
      currentPrice,
      _couponType,
      _couponValue,
    );

    setState(() {
      _discountAmount = discountAmount;
      _finalPrice = PriceCalculator.calculateFinalPrice(
        currentPrice,
        _couponType,
        _couponValue,
      );
    });
  }

  // ========== 购买流程 ==========

  Future<void> _proceedToPurchase() async {
    if (_selectedPeriod == null) {
      XBoardNotification.showError(
          AppLocalizations.of(context).xboardPleaseSelectPaymentPeriod);
      return;
    }

    try {
      String? tradeNo;
      _logger
          .debug('[购买] 开始购买流程，套餐ID: ${widget.plan.id}, 周期: $_selectedPeriod');

      // 显示支付等待页面
      if (mounted) {
        _showPaymentWaiting(null);
        PaymentWaitingManager.updateStep(PaymentStep.cancelingOrders);
      }

      // 创建订单
      _logger.debug('[购买] 创建订单');
      PaymentWaitingManager.updateStep(PaymentStep.createOrder);

      final paymentNotifier = ref.read(xboardPaymentProvider.notifier);
      tradeNo = await paymentNotifier.createOrder(
        planId: widget.plan.id,
        period: _selectedPeriod!,
        couponCode: _couponCode,
      );

      if (tradeNo == null) {
        final errorMessage = ref.read(userUIStateProvider).errorMessage;
        throw Exception(
            '${AppLocalizations.of(context).xboardOrderCreationFailed}: $errorMessage');
      }

      _logger.debug('[购买] 订单创建成功: $tradeNo');
      PaymentWaitingManager.updateTradeNo(tradeNo);

      // 计算实付金额
      final displayFinalPrice = _finalPrice ?? _getCurrentPrice();
      final balanceToUse = _userBalance != null && _userBalance! > 0
          ? (_userBalance! > displayFinalPrice
              ? displayFinalPrice
              : _userBalance!)
          : 0.0;
      final actualPayAmount = displayFinalPrice - balanceToUse;

      _logger.debug(
          '[购买] 实付金额: $actualPayAmount (优惠后价格: $displayFinalPrice, 余额抵扣: $balanceToUse)');

      // 使用 xboardAvailablePaymentMethodsProvider 获取支付方式
      final paymentMethods = ref.read(xboardAvailablePaymentMethodsProvider);

      _logger.info('[购买] 获取到的支付方式数量: ${paymentMethods.length}');
      if (paymentMethods.isNotEmpty) {
        _logger.info('[购买] 支付方式列表:');
        for (var method in paymentMethods) {
          _logger.info('  - ${method.name} (id: ${method.id})');
        }
      } else {
        _logger.error('[购买] ⚠️ 支付方式列表为空！');
      }

      if (paymentMethods.isEmpty) {
        throw Exception('暂无可用的支付方式');
      }

      DomainPaymentMethod? selectedMethod;

      // 如果实付金额为0（余额完全抵扣），自动选择第一个支付方式，跳过用户选择
      if (actualPayAmount <= 0) {
        _logger.debug('[购买] 实付金额为0，自动选择第一个支付方式');
        selectedMethod = paymentMethods.first;
        // 显示支付等待页面
        if (mounted) {
          _showPaymentWaiting(tradeNo);
        }
      } else {
        // 需要实际支付，让用户选择支付方式
        selectedMethod = await _selectPaymentMethod(paymentMethods, tradeNo);
        if (selectedMethod == null) return;
      }

      // 提交支付
      await _submitPayment(tradeNo, selectedMethod);
    } catch (e) {
      _logger.error('购买流程出错: $e');
      if (mounted) {
        PaymentWaitingManager.hide();
        XBoardNotification.showError('操作失败: ${e.toString()}');
      }
    }
  }

  void _showPaymentWaiting(String? tradeNo) {
    PaymentWaitingManager.show(
      context,
      onClose: () => Navigator.of(context).pop(),
      onPaymentSuccess: _handlePaymentSuccess,
      tradeNo: tradeNo,
    );
  }

  void _handlePaymentSuccess() {
    _logger.info('[支付成功] 处理支付成功回调');
    try {
      final userProvider = ref.read(xboardUserProvider.notifier);
      userProvider.refreshSubscriptionInfoAfterPayment();
    } catch (e) {
      _logger.info('[支付成功] 刷新订阅信息失败: $e');
    }

    if (mounted) {
      XBoardNotification.showSuccess(
          AppLocalizations.of(context).xboardPaymentSuccess);
    }

    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        try {
          Navigator.of(context).popUntil((route) => route.isFirst);
        } catch (e) {
          _logger.info('[支付成功] 导航失败: $e');
        }
      }
    });
  }

  Future<DomainPaymentMethod?> _selectPaymentMethod(
    List<DomainPaymentMethod> methods,
    String tradeNo,
  ) async {
    if (methods.length == 1) {
      // 单一支付方式，直接显示等待页面并返回
      if (mounted) {
        _showPaymentWaiting(tradeNo);
      }
      return methods.first;
    }

    PaymentWaitingManager.hide();
    if (!mounted) return null;

    final selected = await PaymentMethodSelectorDialog.show(
      context,
      paymentMethods: methods,
    );

    if (selected == null) {
      _logger.debug('[支付] 用户取消选择支付方式');
      return null;
    }

    if (mounted) {
      _showPaymentWaiting(tradeNo);
    }

    return selected;
  }

  Future<void> _submitPayment(
      String tradeNo, DomainPaymentMethod method) async {
    _logger.debug('[支付] 提交支付: $tradeNo, 方式: ${method.id}');
    PaymentWaitingManager.updateStep(PaymentStep.loadingPayment);
    PaymentWaitingManager.updateStep(PaymentStep.verifyPayment);

    final paymentNotifier = ref.read(xboardPaymentProvider.notifier);
    final paymentResult = await paymentNotifier.submitPayment(
      tradeNo: tradeNo,
      method: method.id.toString(),
    );

    if (paymentResult == null) {
      throw Exception('支付失败: 支付请求返回空结果');
    }

    if (!mounted) return;

    final paymentType = paymentResult['type'] as int? ?? 0;
    final paymentData = paymentResult['data'];

    _logger.debug(
        '[支付] type=$paymentType, data=$paymentData (${paymentData.runtimeType})');

    // type: -1 余额支付成功（data 是 bool）
    // type: 0 跳转支付（data 是 String）
    // type: 1 二维码支付（data 是 String）
    if (paymentType == -1) {
      // 免费订单/余额支付，data 是 bool
      if (paymentData == true) {
        await _handleBalancePaymentSuccess();
      } else {
        throw Exception('支付失败: 余额支付未成功 (data=$paymentData)');
      }
    } else if (paymentData != null &&
        paymentData is String &&
        paymentData.isNotEmpty) {
      // 付费订单，data 是支付URL（String）
      PaymentWaitingManager.updateStep(PaymentStep.waitingPayment);
      await _launchPaymentUrl(paymentData, tradeNo);
    } else {
      throw Exception(
          '支付失败: 未获取到有效的支付数据 (type=$paymentType, data=$paymentData)');
    }
  }

  Future<void> _handleBalancePaymentSuccess() async {
    _logger.debug('[支付] 余额支付成功');
    PaymentWaitingManager.hide();

    try {
      final userProvider = ref.read(xboardUserProvider.notifier);
      userProvider.refreshSubscriptionInfoAfterPayment();
    } catch (e) {
      _logger.debug('[余额支付] 刷新订阅信息失败: $e');
    }

    if (mounted) {
      XBoardNotification.showSuccess(
          AppLocalizations.of(context).xboardPaymentSuccess);

      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          try {
            Navigator.of(context).popUntil((route) => route.isFirst);
          } catch (e) {
            _logger.debug('[余额支付] 导航失败: $e');
          }
        }
      });
    }
  }

  Future<void> _launchPaymentUrl(String url, String tradeNo) async {
    try {
      if (!mounted) return;

      await Clipboard.setData(ClipboardData(text: url));
      final uri = Uri.parse(url);

      if (!await canLaunchUrl(uri)) {
        throw Exception('无法打开支付链接');
      }

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        throw Exception('无法启动外部浏览器');
      }

      _logger.debug('[支付] 支付页面已在浏览器中打开: $tradeNo');
    } catch (e) {
      if (mounted) {
        PaymentWaitingManager.hide();
        XBoardNotification.showError('打开支付页面失败: ${e.toString()}');
      }
    }
  }

  // ========== UI 构建 ==========

  /// 周期 → 月数（一次性为 0，不折算月价）
  static const Map<String, int> _periodMonths = {
    'month_price': 1,
    'quarter_price': 3,
    'half_year_price': 6,
    'year_price': 12,
    'two_year_price': 24,
    'three_year_price': 36,
    'onetime_price': 0,
  };

  /// 周期 → 大价格后面的后缀
  static const Map<String, String> _periodSuffix = {
    'month_price': '/月付',
    'quarter_price': '/季付',
    'half_year_price': '/半年付',
    'year_price': '/年付',
    'two_year_price': '/两年付',
    'three_year_price': '/三年付',
    'onetime_price': '',
  };

  static const Color _priceOrange = Color(0xFFFFB020);
  static const Color _warnOrange = Color(0xFFF5A524);

  /// 套餐流量配额（0 视为不限/按量）
  String _quotaValue() {
    if (widget.plan.transferQuota <= 0) return context.xb('不限', 'Unlimited');
    return widget.plan.formattedTraffic;
  }

  /// 流量标题：一次性套餐按"一次性"计，其余按"每月"
  String _quotaLabel() => _selectedPeriod == 'onetime_price'
      ? context.xb('一次性流量', 'One-time')
      : context.xb('每月流量', 'Traffic / mo');

  String _money(double v) => '\u00a5${v.toStringAsFixed(2)}';
  String _plain(double v) => v.toStringAsFixed(2);

  int get _months => _periodMonths[_selectedPeriod] ?? 0;

  /// 相对月付的折扣百分比（向上取整，1.96% → 2%）
  int? _savePercent(Map<String, dynamic> period) {
    final monthly = widget.plan.monthlyPrice;
    final months = _periodMonths[period['period']] ?? 0;
    final price = (period['price'] as num?)?.toDouble() ?? 0;
    if (monthly == null || monthly <= 0 || months <= 1 || price <= 0) {
      return null;
    }
    final full = monthly * months;
    if (price >= full) return null;
    final pct = ((1 - price / full) * 100).ceil();
    return pct <= 0 ? null : pct;
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: XbColors.textSub,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  /// 顶部套餐卡：名称 / 当前套餐 / 大价格 / 三个配额指标
  Widget _heroCard(bool isCurrent) {
    final plan = widget.plan;
    final price = _getCurrentPrice();
    final suffix = _periodSuffix[_selectedPeriod] ?? '';
    final speed = (plan.speedLimit ?? 0) > 0
        ? '${plan.speedLimit} Mbps'
        : context.xb('不限', 'Unlimited');
    final devices = (plan.deviceLimit ?? 0) > 0
        ? '${plan.deviceLimit}'
        : context.xb('不限', 'Unlimited');

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        gradient: XbColors.cardGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        boxShadow: [
          BoxShadow(
            color: XbColors.brand.withValues(alpha: 0.28),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  plan.name,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: XbColors.onCard,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (isCurrent)
                Container(
                  margin: const EdgeInsets.only(left: 10, top: 2),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: XbColors.teal.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                        color: XbColors.teal.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    context.xb('当前套餐', 'Current'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: XbColors.teal,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '\u00a5',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: XbColors.onCard,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                _plain(price),
                style: TextStyle(
                  fontSize: 42,
                  height: 1.0,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: XbColors.onCard,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                suffix,
                style: TextStyle(fontSize: 12.5, color: XbColors.onCardSub),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.xb('按周期计费，到期续费即可', 'Billed per cycle, renew anytime'),
            style: TextStyle(fontSize: 11.5, color: XbColors.onCardSub),
          ),
          const SizedBox(height: 18),
          Container(
            height: 1,
            color: Colors.white.withValues(alpha: 0.08),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _metric(
                  Icons.data_usage_rounded,
                  _quotaValue(),
                  _quotaLabel(),
                  const Color(0xFF8C93FF),
                  const Color(0xFF5B4BD6),
                ),
              ),
              Expanded(
                child: _metric(
                  Icons.speed_rounded,
                  speed,
                  context.xb('带宽', 'Speed'),
                  const Color(0xFF59C3FF),
                  const Color(0xFF3B6BE8),
                ),
              ),
              Expanded(
                child: _metric(
                  Icons.devices_rounded,
                  devices,
                  context.xb('设备', 'Devices'),
                  const Color(0xFF8B7BFF),
                  const Color(0xFF5B4BD6),
                ),
              ),
            ],
          ),
          if ((plan.resetPrice ?? 0) > 0) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.restart_alt_rounded,
                    size: 15, color: XbColors.onCardSub),
                const SizedBox(width: 6),
                Text(
                  context.xb('流量用完后可购买重置包', 'Top up traffic anytime'),
                  style: TextStyle(fontSize: 11.5, color: XbColors.onCardSub),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _metric(
    IconData icon,
    String value,
    String label,
    Color a,
    Color b,
  ) {
    return Column(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: XbDeco.icon(a, b, radius: 14),
          child: Icon(icon, size: 21, color: Colors.white),
        ),
        const SizedBox(height: 10),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: XbColors.onCard,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: XbColors.onCardSub),
        ),
      ],
    );
  }

  /// 选择周期：两列卡片
  Widget _periodGrid(List<Map<String, dynamic>> periods) {
    if (periods.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final p in periods)
              SizedBox(width: width, child: _periodTile(p)),
          ],
        );
      },
    );
  }

  Widget _periodTile(Map<String, dynamic> period) {
    final key = period['period'] as String;
    final selected = _selectedPeriod == key;
    final price = (period['price'] as num).toDouble();
    final months = _periodMonths[key] ?? 0;
    final save = _savePercent(period);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() {
          _selectedPeriod = key;
          if (_couponCode != null) _recalculateDiscount();
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          color: selected
              ? XbColors.brand.withValues(alpha: 0.16)
              : XbColors.cardFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? XbColors.brandSoft : XbColors.outline,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    period['label'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? XbColors.text : XbColors.textSub,
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: XbColors.brandSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_rounded,
                        size: 13, color: Colors.white),
                  )
                else if (save != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: _warnOrange.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      context.xb('省 $save%', 'Save $save%'),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _warnOrange,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _money(price),
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: XbColors.text,
                letterSpacing: -0.3,
              ),
            ),
            if (months > 1) ...[
              const SizedBox(height: 3),
              Text(
                '${_money(price / months)}${context.xb('/月', '/mo')}',
                style: TextStyle(fontSize: 11, color: XbColors.textDim),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 重置流量：仅套餐带重置价时出现（纯展示，重置走套餐列表/客服，不伪造下单周期）
  Widget _resetCard() {
    final price = widget.plan.resetPrice ?? 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: XbColors.cardFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: XbColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.xb('重置流量', 'Reset traffic'),
            style: TextStyle(fontSize: 12.5, color: XbColors.textSub),
          ),
          const SizedBox(height: 6),
          Text(
            _money(price),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: XbColors.text,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            context.xb('重置本期流量', 'Reset current period usage'),
            style: TextStyle(fontSize: 11, color: XbColors.textDim),
          ),
        ],
      ),
    );
  }

  Widget _couponRow() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
      decoration: BoxDecoration(
        color: XbColors.fieldFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: XbColors.outline),
      ),
      child: Row(
        children: [
          Icon(Icons.local_offer_outlined, size: 18, color: XbColors.textDim),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _couponController,
              onChanged: (_) => _clearCoupon(),
              style: TextStyle(fontSize: 13, color: XbColors.text),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: context.xb('输入优惠码（可选）', 'Coupon code (optional)'),
                hintStyle: TextStyle(fontSize: 13, color: XbColors.textDim),
              ),
            ),
          ),
          TextButton(
            onPressed: _isCouponValidating ? null : _validateCoupon,
            style: TextButton.styleFrom(
              minimumSize: const Size(56, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: _isCouponValidating
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    context.xb('使用', 'Apply'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: XbColors.blue,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _descRow(IconData icon, String title, String value, Color tint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: tint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: XbColors.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: XbColors.textSub,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _descCard() {
    final plan = widget.plan;
    final speed = (plan.speedLimit ?? 0) > 0
        ? '${plan.speedLimit} Mbps'
        : context.xb('不限', 'Unlimited');
    final devices = (plan.deviceLimit ?? 0) > 0
        ? context.xb(
            '${plan.deviceLimit} 台设备同时在线', '${plan.deviceLimit} devices')
        : context.xb('不限设备数', 'Unlimited devices');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: XbDeco.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _descRow(
            Icons.bar_chart_rounded,
            _selectedPeriod == 'onetime_price'
                ? context.xb('一次性流量配额', 'One-time quota')
                : context.xb('每月流量配额', 'Monthly quota'),
            '${_quotaValue()} \u00b7 ${_selectedPeriod == 'onetime_price' ? context.xb('一次性到账，用完为止', 'granted once, until used up') : context.xb('按账期重置', 'resets each cycle')}',
            const Color(0xFF8C93FF),
          ),
          _descRow(
            Icons.speed_rounded,
            context.xb('带宽', 'Bandwidth'),
            speed,
            const Color(0xFF59C3FF),
          ),
          _descRow(
            Icons.devices_rounded,
            context.xb('设备数量', 'Devices'),
            devices,
            const Color(0xFF8B7BFF),
          ),
          if (plan.tags.isNotEmpty) ...[
            const SizedBox(height: 2),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in plan.tags)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: XbColors.brand.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: XbColors.brandSoft,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          if ((plan.description ?? '').trim().isNotEmpty) ...[
            PlanDescriptionWidget(
              content: plan.description!.trim(),
              rich: true,
            ),
            const SizedBox(height: 14),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF8C471), Color(0xFFF79A6B)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              context.xb('仅限个人使用 \u00b7 不支持退款',
                  'Personal use only \u00b7 non-refundable'),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF35240A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _payButton({double height = 48}) {
    final paymentState = ref.watch(userUIStateProvider);
    final busy = paymentState.isLoading;
    return GestureDetector(
      onTap: busy ? null : _proceedToPurchase,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: XbColors.brandGradient,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: XbColors.brand.withValues(alpha: busy ? 0.10 : 0.38),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                AppLocalizations.of(context).xboardConfirmPurchase,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 0.6,
                ),
              ),
      ),
    );
  }

  /// 底部固定合计栏
  Widget _bottomBar() {
    final payable = _finalPrice ?? _getCurrentPrice();
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
      decoration: BoxDecoration(
        color: XbColors.bgTop,
        border: Border(top: BorderSide(color: XbColors.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.xb('合计', 'Total'),
                  style: TextStyle(fontSize: 11.5, color: XbColors.textSub),
                ),
                const SizedBox(height: 2),
                Text(
                  _money(payable),
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: _priceOrange,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 18),
            Expanded(child: _payButton()),
          ],
        ),
      ),
    );
  }

  List<Widget> _contentSlivers(bool isCurrent) {
    final periods = _getAvailablePeriods(context);
    final plan = widget.plan;
    return [
      _heroCard(isCurrent),
      const SizedBox(height: 20),
      if (periods.isNotEmpty) ...[
        _sectionTitle(context.xb('选择周期', 'Billing cycle')),
        _periodGrid(periods),
        const SizedBox(height: 20),
      ],
      if ((plan.resetPrice ?? 0) > 0) ...[
        _resetCard(),
        const SizedBox(height: 20),
      ],
      _sectionTitle(context.xb('优惠券', 'Coupon')),
      _couponRow(),
      if (_couponErrorMessage != null) ...[
        const SizedBox(height: 8),
        Text(
          _couponErrorMessage!,
          style: TextStyle(fontSize: 11.5, color: XbColors.danger),
        ),
      ],
      if ((_discountAmount ?? 0) > 0) ...[
        const SizedBox(height: 8),
        Text(
          context.xb(
            '已优惠 ${_money(_discountAmount!)}',
            'Discount ${_money(_discountAmount!)}',
          ),
          style: TextStyle(fontSize: 11.5, color: XbColors.ok),
        ),
      ],
      const SizedBox(height: 20),
      _sectionTitle(context.xb('套餐说明', 'Plan details')),
      _descCard(),
      const SizedBox(height: 16),
      if (widget.embedded) _payButton(height: 54),
      const SizedBox(height: 8),
    ];
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider);
    final user = ref.watch(xboardUserProvider).userInfo;
    final isCurrent = user?.planId != null && user!.planId == widget.plan.id;

    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, widget.embedded ? 16 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _contentSlivers(isCurrent),
          ),
        ),
      ),
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: XbColors.bg,
      appBar: AppBar(
        backgroundColor: XbColors.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(context.xb('套餐详情', 'Plan details'), style: XbText.title),
      ),
      body: content,
      bottomNavigationBar: _bottomBar(),
    );
  }
}
