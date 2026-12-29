import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/subscription/providers/xboard_subscription_provider.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'plan_purchase_page.dart';
import '../widgets/gift_card_panel.dart';
import '../widgets/plan_description_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PlansView extends ConsumerStatefulWidget {
  const PlansView({super.key});
  @override
  ConsumerState<PlansView> createState() => _PlansViewState();
}

enum _PlanCategory { all, recurring, onetime }

class _PlansViewState extends ConsumerState<PlansView> {
  DomainPlan? _selectedPlan; // 桌面端选中的套餐
  bool _hasCheckedUrlParams = false; // 标记是否已检查URL参数
  _PlanCategory _category = _PlanCategory.all; // 套餐分类：全部 / 周期 / 一次性

  /// 周期性订阅：月付 / 季付 / 半年付 / 年付 / 两年 / 三年
  bool _isRecurring(DomainPlan plan) =>
      plan.monthlyPrice != null ||
      plan.quarterlyPrice != null ||
      plan.halfYearlyPrice != null ||
      plan.yearlyPrice != null ||
      plan.twoYearPrice != null ||
      plan.threeYearPrice != null;

  /// 一次性购买（按量/买断）
  bool _isOnetime(DomainPlan plan) => plan.onetimePrice != null;

  List<DomainPlan> _filterPlans(List<DomainPlan> plans) {
    switch (_category) {
      case _PlanCategory.all:
        return plans;
      case _PlanCategory.recurring:
        return plans.where(_isRecurring).toList();
      case _PlanCategory.onetime:
        return plans.where(_isOnetime).toList();
    }
  }

  Widget _buildCategoryBar() {
    const items = [
      (_PlanCategory.all, '全部', 'All'),
      (_PlanCategory.recurring, '周期性订阅', 'Recurring'),
      (_PlanCategory.onetime, '一次性', 'One-time'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: XbColors.outline,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            for (final item in items)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _category = item.$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _category == item.$1
                          ? XbColors.brand
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      context.xb(item.$2, item.$3),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: _category == item.$1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _category == item.$1
                            ? Colors.white
                            : XbColors.textSub,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final subscriptionNotifier =
          ref.read(xboardSubscriptionProvider.notifier);
      subscriptionNotifier.autoRefreshIfNeeded();

      // 检查URL参数中是否有planId
      _checkUrlParams();
    });
  }

  void _checkUrlParams() {
    if (_hasCheckedUrlParams) return;
    _hasCheckedUrlParams = true;

    // 获取URL参数
    final state = GoRouterState.of(context);
    final planIdStr = state.uri.queryParameters['planId'];

    if (planIdStr != null) {
      final planId = int.tryParse(planIdStr);
      if (planId != null) {
        // 查找对应的套餐
        final plans = ref.read(xboardSubscriptionProvider);
        DomainPlan? plan;
        try {
          plan = plans.firstWhere((p) => p.id == planId);
        } catch (e) {
          plan = null;
        }

        if (plan != null) {
          // UI层：从URL参数选中套餐
          setState(() {
            _selectedPlan = plan;
          });
        }
      }
    }
  }

  Future<void> _refreshPlans() async {
    final subscriptionNotifier = ref.read(xboardSubscriptionProvider.notifier);
    await subscriptionNotifier.refreshPlans();
  }

  void _backToPlans() {
    setState(() {
      _selectedPlan = null;
    });
  }

  String _formatPrice(double? price) {
    if (price == null) return '-';
    return '¥${price.toStringAsFixed(2)}';
  }

  String _getLowestPrice(DomainPlan plan) {
    List<double> prices = [];
    if (plan.monthlyPrice != null) prices.add(plan.monthlyPrice!);
    if (plan.quarterlyPrice != null) prices.add(plan.quarterlyPrice!);
    if (plan.halfYearlyPrice != null) prices.add(plan.halfYearlyPrice!);
    if (plan.yearlyPrice != null) prices.add(plan.yearlyPrice!);
    if (plan.twoYearPrice != null) prices.add(plan.twoYearPrice!);
    if (plan.threeYearPrice != null) prices.add(plan.threeYearPrice!);
    if (plan.onetimePrice != null) prices.add(plan.onetimePrice!);
    if (prices.isEmpty) return '-';
    final lowestPrice = prices.reduce((a, b) => a < b ? a : b);
    return _formatPrice(lowestPrice);
  }

  String _getSpeedLimitText(DomainPlan plan) {
    if ((plan.speedLimit ?? 0) <= 0) {
      return AppLocalizations.of(context).xboardUnlimited; // 不限速
    }
    return '${plan.speedLimit} Mbps';
  }

  Widget _buildPlanCard(DomainPlan plan) {
    final isDesktop = MediaQuery.of(context).size.width > 768;
    return XbCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: XbDeco.icon(
                    const Color(0xFF8C93FF), const Color(0xFF5B4BD6)),
                child: const Icon(Icons.local_fire_department_rounded,
                    size: 19, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  plan.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: XbColors.text,
                  ),
                ),
              ),
              if (plan.hasPrice)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: XbColors.brandGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _getLowestPrice(plan),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(Icons.data_usage_rounded,
                  '${AppLocalizations.of(context).xboardTraffic} ${plan.transferQuota <= 0 ? context.xb('不限', 'Unlimited') : plan.formattedTraffic}'),
              _chip(
                  Icons.speed_rounded,
                  (plan.speedLimit ?? 0) <= 0
                      ? context.xb('不限速', 'No limit')
                      : '${context.xb('限速', 'Limit')} ${plan.speedLimit} Mbps'),
            ],
          ),
          if (plan.description != null && plan.description!.isNotEmpty) ...[
            const SizedBox(height: 12),
            PlanDescriptionWidget(
              content: plan.description!,
              rich: true,
              maxHeight: 380,
            ),
          ],
          if (plan.hasPrice) ...[
            const SizedBox(height: 14),
            GestureDetector(
              onTap: () => _navigateToPurchase(plan),
              child: Container(
                height: isDesktop ? 42 : 46,
                decoration: BoxDecoration(
                  gradient: XbColors.brandGradient,
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: Text(
                  appLocalizations.xboardBuyNow,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: XbColors.outline,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: XbColors.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: XbColors.textSub),
          const SizedBox(width: 5),
          Text(text, style: TextStyle(fontSize: 11, color: XbColors.textSub)),
        ],
      ),
    );
  }

  void _navigateToPurchase(DomainPlan plan) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 768;

    if (isDesktop) {
      // 桌面端：内嵌显示
      setState(() {
        _selectedPlan = plan;
      });
    } else {
      // 移动端：使用 Navigator.push 导航，自动有返回按钮
      context.push('/plans/purchase', extra: plan);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 768;

    final scaffold = Scaffold(
      appBar: _selectedPlan != null && isDesktop
          // 桌面端购买页面：显示返回按钮的 AppBar
          ? AppBar(
              backgroundColor: XbColors.bg,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: _backToPlans,
                tooltip: context.xb('返回', 'Back'),
              ),
              title: Text(appLocalizations.xboardPurchaseSubscription,
                  style: TextStyle(fontSize: 15, color: XbColors.text)),
              elevation: 0,
              scrolledUnderElevation: 0,
            )
          // 套餐列表：移动端才显示 AppBar
          : isDesktop
              ? null
              : AppBar(
                  backgroundColor: XbColors.bg,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  titleSpacing: 16,
                  title: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.xb('商店', 'Store'), style: XbText.h1),
                      const SizedBox(width: 10),
                      const GiftCardEntryChip(),
                    ],
                  ),
                ),
      body: isDesktop && _selectedPlan != null
          // 桌面端：显示购买页面（嵌入模式，无 Scaffold）
          ? PlanPurchasePage(
              plan: _selectedPlan!,
              embedded: true,
              onBack: _backToPlans,
            )
          // 显示套餐列表
          : RefreshIndicator(
              onRefresh: _refreshPlans,
              child: Consumer(
                builder: (context, ref, child) {
                  final plans = ref.watch(xboardSubscriptionProvider);
                  final uiState = ref.watch(userUIStateProvider);
                  if (uiState.isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (uiState.errorMessage != null) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 62,
                              height: 62,
                              decoration: XbDeco.icon(const Color(0xFF8C93FF),
                                  const Color(0xFF5B4BD6)),
                              child: const Icon(Icons.shopping_bag_rounded,
                                  size: 30, color: Colors.white),
                            ),
                            const SizedBox(height: 16),
                            Text(context.xb('暂时无法获取套餐', 'Plans unavailable'),
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: XbColors.text)),
                            const SizedBox(height: 6),
                            Text(
                              uiState.errorMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 11.5, color: XbColors.textDim),
                            ),
                            const SizedBox(height: 16),
                            GestureDetector(
                              onTap: _refreshPlans,
                              child: Container(
                                height: 40,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 22),
                                decoration: BoxDecoration(
                                  gradient: XbColors.brandGradient,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  appLocalizations.xboardRetry,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (plans.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: XbDeco.icon(const Color(0xFF8C93FF),
                                const Color(0xFF5B4BD6)),
                            child: const Icon(Icons.shopping_bag_rounded,
                                size: 30, color: Colors.white),
                          ),
                          const SizedBox(height: 16),
                          Text(context.xb('暂无套餐', 'No plans yet'),
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: XbColors.text)),
                          const SizedBox(height: 6),
                          Text(
                              context.xb(
                                  '上架后会自动显示在这里', 'New plans will appear here'),
                              style: TextStyle(
                                  fontSize: 11.5, color: XbColors.textDim)),
                        ],
                      ),
                    );
                  }
                  final screenWidth = MediaQuery.of(context).size.width;
                  final isDesktop = screenWidth > 768;
                  final filtered = _filterPlans(plans);
                  if (isDesktop) {
                    return Column(
                      children: [
                        _buildCategoryBar(),
                        Expanded(
                          child: filtered.isEmpty
                              ? Center(
                                  child: Text(
                                    context.xb(
                                        '该分类暂无套餐', 'No plans in this category'),
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        color: XbColors.textSub),
                                  ),
                                )
                              : SingleChildScrollView(
                                  padding: const EdgeInsets.all(16),
                                  child: Wrap(
                                    spacing: 16,
                                    runSpacing: 16,
                                    children: filtered.map((plan) {
                                      return SizedBox(
                                        width: 350, // 固定宽度
                                        child: _buildPlanCard(plan),
                                      );
                                    }).toList(),
                                  ),
                                ),
                        ),
                      ],
                    );
                  } else {
                    return Column(
                      children: [
                        _buildCategoryBar(),
                        Expanded(
                          child: filtered.isEmpty
                              ? Center(
                                  child: Text(
                                    context.xb(
                                        '该分类暂无套餐', 'No plans in this category'),
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        color: XbColors.textSub),
                                  ),
                                )
                              : ListView.builder(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                  itemCount: filtered.length,
                                  itemBuilder: (context, index) {
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: _buildPlanCard(filtered[index]),
                                    );
                                  },
                                ),
                        ),
                      ],
                    );
                  }
                },
              ),
            ),
    );

    // 移动端需要拦截返回按钮，桌面端直接返回 scaffold
    if (isDesktop) {
      return scaffold;
    } else {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          context.go('/');
        },
        child: scaffold,
      );
    }
  }
}
