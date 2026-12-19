import 'package:fl_clash/xboard/features/subscription/pages/xboard_home_page.dart';
import 'package:fl_clash/xboard/features/servers/pages/xb_servers_page.dart';
import 'package:fl_clash/xboard/features/servers/pages/xb_network_check_page.dart';
import 'package:fl_clash/xboard/features/servers/pages/xb_unlock_check_page.dart';
import 'package:fl_clash/xboard/features/profile/pages/xb_me_page.dart';
import 'package:fl_clash/xboard/features/profile/pages/xb_account_page.dart';
import 'package:fl_clash/xboard/features/notice/pages/xb_notice_page.dart';
import 'package:fl_clash/xboard/features/payment/pages/plans.dart';
import 'package:fl_clash/xboard/features/payment/pages/plan_purchase_page.dart';
import 'package:fl_clash/xboard/features/payment/pages/payment_gateway_page.dart';
import 'package:fl_clash/xboard/features/online_support/pages/online_support_page.dart';
import 'package:fl_clash/xboard/features/support/pages/xb_contact_page.dart';
import 'package:fl_clash/xboard/features/ticket/pages/ticket_list_page.dart';
import 'package:fl_clash/xboard/features/ticket/pages/ticket_detail_page.dart';
import 'package:fl_clash/xboard/features/ticket/pages/create_ticket_page.dart';
import 'package:fl_clash/xboard/features/invite/pages/invite_referral_page.dart';
import 'package:fl_clash/xboard/features/order/pages/order_list_page.dart';
import 'package:fl_clash/xboard/features/help/pages/help_center_page.dart';
import 'package:fl_clash/xboard/features/traffic/pages/traffic_log_page.dart';
import 'package:fl_clash/xboard/features/settings/pages/xb_dns_page.dart';
import 'package:fl_clash/xboard/features/settings/pages/xb_settings_page.dart';
import 'package:fl_clash/xboard/features/settings/pages/xb_lan_sharing_page.dart';
import 'package:fl_clash/xboard/features/settings/pages/xb_routing_page.dart';
import 'package:fl_clash/xboard/features/settings/pages/xb_feedback_page.dart';
import 'package:fl_clash/xboard/features/settings/pages/xb_connection_mode_page.dart';
import 'package:fl_clash/xboard/features/update_check/pages/xb_update_page.dart';
import 'package:fl_clash/xboard/features/help/pages/knowledge_detail_page.dart';
import 'package:fl_clash/xboard/features/help/providers/knowledge_provider.dart';
import 'package:fl_clash/xboard/features/auth/pages/login_page.dart';
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'shell_layout.dart';

/// XBoard 路由定义
/// 使用 go_router 实现类型安全的声明式路由

// 路由列表
final List<RouteBase> routes = [
  // StatefulShellRoute - 包含侧边栏的主框架，保持各分支状态
  StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) {
      return AdaptiveShellLayout(child: navigationShell);
    },
    branches: [
      // 首页分支
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/',
            name: 'home',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: XBoardHomePage(),
            ),
          ),
        ],
      ),

      // 节点分支
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/servers',
            name: 'servers',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: XbServersPage(),
            ),
            routes: [
              GoRoute(
                path: 'network-check',
                name: 'network_check',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: XbNetworkCheckPage(),
                ),
              ),
              GoRoute(
                path: 'unlock-check',
                name: 'unlock_check',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: XbUnlockCheckPage(),
                ),
              ),
            ],
          ),
        ],
      ),

      // 套餐列表分支
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/plans',
            name: 'plans',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: PlansView(),
            ),
          ),
        ],
      ),

      // 在线客服分支
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/support',
            name: 'support',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: OnlineSupportPage(),
            ),
          ),
        ],
      ),

      // 我的分支
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/me',
            name: 'me',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: XbMePage(),
            ),
          ),
        ],
      ),

      // 邀请页面分支
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/invite',
            name: 'invite',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: InviteReferralPage(),
            ),
          ),
        ],
      ),
    ],
  ),

  // 套餐购买页面（全屏，不在 Shell 内）
  GoRoute(
    path: '/plans/purchase',
    name: 'plan_purchase',
    pageBuilder: (context, state) {
      final plan = state.extra as DomainPlan;
      return MaterialPage(
        child: PlanPurchasePage(plan: plan),
      );
    },
  ),

  // 支付网关页面
  GoRoute(
    path: '/payment/gateway',
    name: 'payment_gateway',
    pageBuilder: (context, state) {
      final params = state.extra as Map<String, dynamic>?;
      return MaterialPage(
        child: PaymentGatewayPage(
          paymentUrl: params?['paymentUrl'] as String? ?? '',
          tradeNo: params?['tradeNo'] as String? ?? '',
        ),
      );
    },
  ),

  // 订单记录页面
  GoRoute(
    path: '/orders',
    name: 'orders',
    pageBuilder: (context, state) => const MaterialPage(
      child: OrderListPage(),
    ),
  ),

  // 流量使用明细页面
  GoRoute(
    path: '/traffic',
    name: 'traffic',
    pageBuilder: (context, state) => const MaterialPage(
      child: TrafficLogPage(),
    ),
  ),

  // 邀请返利独立页面
  GoRoute(
    path: '/invite/referral',
    name: 'invite_referral',
    pageBuilder: (context, state) => const MaterialPage(
      child: InviteReferralPage(),
    ),
  ),

  // 知识库文章详情页面
  GoRoute(
    path: '/knowledge/detail',
    name: 'knowledge_detail',
    pageBuilder: (context, state) {
      final article = state.extra as KnowledgeArticle;
      return MaterialPage(
        child: KnowledgeDetailPage(article: article),
      );
    },
  ),

  // 账号页面
  GoRoute(
    path: '/account',
    name: 'account',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbAccountPage(),
    ),
  ),

  // 局域网共享页面
  GoRoute(
    path: '/lan-sharing',
    name: 'lan_sharing',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbLanSharingPage(),
    ),
  ),

  // 设置页面
  GoRoute(
    path: '/settings',
    name: 'settings',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbSettingsPage(),
    ),
  ),

  // 版本与更新页面
  GoRoute(
    path: '/update',
    name: 'update',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbUpdatePage(),
    ),
  ),

  // 通知页面
  GoRoute(
    path: '/notice',
    name: 'notice',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbNoticePage(),
    ),
  ),

  // 帮助中心页面
  GoRoute(
    path: '/help',
    name: 'help',
    pageBuilder: (context, state) => const MaterialPage(
      child: HelpCenterPage(),
    ),
  ),

  // 路由规则页面
  GoRoute(
    path: '/routing',
    name: 'routing',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbRoutingPage(),
    ),
  ),

  // DNS 设置页面
  GoRoute(
    path: '/dns',
    name: 'dns',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbDnsPage(),
    ),
  ),

  // 连接模式页面
  GoRoute(
    path: '/connection-mode',
    name: 'connection_mode',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbConnectionModePage(),
    ),
  ),

  // 反馈问题页面
  GoRoute(
    path: '/feedback',
    name: 'feedback',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbFeedbackPage(),
    ),
  ),

  // 联系客服（二级页：工单 / 在线客服）
  GoRoute(
    path: '/contact',
    name: 'contact',
    pageBuilder: (context, state) => const MaterialPage(
      child: XbContactPage(),
    ),
  ),

  // 工单列表页面
  GoRoute(
    path: '/ticket',
    name: 'ticket',
    pageBuilder: (context, state) => const MaterialPage(
      child: TicketListPage(),
    ),
  ),

  // 新建工单页面
  GoRoute(
    path: '/ticket/create',
    name: 'ticket_create',
    pageBuilder: (context, state) => const MaterialPage(
      child: CreateTicketPage(),
    ),
  ),

  // 工单详情页面
  GoRoute(
    path: '/ticket/:id',
    name: 'ticket_detail',
    pageBuilder: (context, state) {
      final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
      return MaterialPage(
        child: TicketDetailPage(ticketId: id),
      );
    },
  ),

  // 登录页面
  GoRoute(
    path: '/login',
    name: 'login',
    pageBuilder: (context, state) => const MaterialPage(
      child: LoginPage(),
    ),
  ),

  // 加载页面
  GoRoute(
    path: '/loading',
    name: 'loading',
    pageBuilder: (context, state) => const MaterialPage(
      child: Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      ),
    ),
  ),
];

/// 不带过渡动画的 Page
class NoTransitionPage<T> extends Page<T> {
  const NoTransitionPage({
    required this.child,
    super.key,
    super.name,
  });

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) {
    return PageRouteBuilder<T>(
      settings: this,
      pageBuilder: (context, animation, secondaryAnimation) => child,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }
}
