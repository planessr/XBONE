import 'dart:async';
import 'dart:io';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_clash/l10n/l10n.dart';

import 'package:fl_clash/xboard/features/shared/shared.dart';
import 'package:fl_clash/xboard/features/latency/services/auto_latency_service.dart';
import 'package:fl_clash/xboard/features/subscription/services/subscription_status_checker.dart';
import 'package:fl_clash/xboard/features/profile/providers/profile_import_provider.dart';
import 'package:fl_clash/xboard/features/support/crisp_service.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import '../widgets/xboard_connect_button.dart';

class XBoardHomePage extends ConsumerStatefulWidget {
  const XBoardHomePage({super.key});
  @override
  ConsumerState<XBoardHomePage> createState() => _XBoardHomePageState();
}

class _XBoardHomePageState extends ConsumerState<XBoardHomePage>
    with AutomaticKeepAliveClientMixin {
  bool _hasInitialized = false;
  bool _hasStartedLatencyTesting = false;
  bool _hasCheckedSubscriptionStatus = false;

  @override
  bool get wantKeepAlive => true; // 保持页面状态，防止重建

  /// 打开 Crisp 在线客服，自动带上当前登录邮箱与昵称。
  void _openSupport(BuildContext context) async {
    final authState = ref.read(xboardUserProvider);
    final email = authState.email;
    final userInfo = ref.read(userInfoProvider);

    String? nickName;
    final meta = userInfo?.metadata;
    if (meta != null) {
      nickName =
          (meta['username'] ?? meta['nickname'] ?? meta['name'])?.toString();
    }
    if ((nickName == null || nickName.isEmpty) &&
        email != null &&
        email.contains('@')) {
      nickName = email.split('@').first;
    }

    await CrispService.openChat(email: email, nickName: nickName);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_hasInitialized) return;
      _hasInitialized = true;
      final userState = ref.read(xboardUserProvider);
      if (userState.isAuthenticated) {
        // 等待订阅导入完成后再检查订阅状态
        _waitForSubscriptionImportThenCheck();
      }
      autoLatencyService.initialize(ref);
      _waitForGroupsAndStartTesting();
    });
    ref.listenManual(xboardUserProvider, (previous, next) {
      if (next.errorMessage == 'TOKEN_EXPIRED') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showTokenExpiredDialog();
        });
      }
    });

    // 监听订阅导入完成事件
    ref.listenManual(profileImportProvider, (previous, next) {
      // 从导入中变为完成（成功或失败）
      if (previous?.isImporting == true &&
          !next.isImporting &&
          !_hasCheckedSubscriptionStatus) {
        _hasCheckedSubscriptionStatus = true;
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            subscriptionStatusChecker.checkSubscriptionStatusOnStartup(
                context, ref);
          }
        });
      }
    });

    ref.listenManual(currentProfileProvider, (previous, next) {
      if (previous?.label != next?.label && previous != null) {
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) {
            autoLatencyService.testCurrentNode(forceTest: true);
          }
        });
      }
    });
    ref.listenManual(groupsProvider, (previous, next) {
      if ((previous?.isEmpty ?? true) &&
          next.isNotEmpty &&
          !_hasStartedLatencyTesting) {
        _hasStartedLatencyTesting = true;
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            _performInitialLatencyTest();
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // 必须调用，配合 AutomaticKeepAliveClientMixin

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
          child: Column(
            children: [
              XbTopBar(
                onBell: () => context.push('/notice'),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: const [
                    // 原版顶部大圆球 → 本项目定稿的长条启动按钮
                    XBoardConnectButton(isFloating: false),
                    SizedBox(height: 12),
                    _XbHomeTunCard(),
                    SizedBox(height: 12),
                    _XbHomeServerCard(),
                    SizedBox(height: 12),
                    _XbHomeDataLeftCard(),
                    SizedBox(height: 12),
                    _XbHomeModeCard(),
                    SizedBox(height: 12),
                    _XbHomeSpeedCard(),
                    SizedBox(height: 14),
                    XBoardOutboundMode(),
                    SizedBox(height: 16),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 等待订阅导入完成后再检查订阅状态（备用方案）
  /// 如果3秒后还没有触发导入完成监听器，则主动检查
  void _waitForSubscriptionImportThenCheck() async {
    await Future.delayed(const Duration(seconds: 3));

    // 如果已经通过监听器检查过了，就不再检查
    if (_hasCheckedSubscriptionStatus) {
      return;
    }

    _hasCheckedSubscriptionStatus = true;
    if (mounted) {
      subscriptionStatusChecker.checkSubscriptionStatusOnStartup(context, ref);
    }
  }

  void _showTokenExpiredDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(appLocalizations.xboardTokenExpiredTitle),
        content: Text(appLocalizations.xboardTokenExpiredContent),
        actions: [
          TextButton(
            onPressed: () async {
              final userNotifier = ref.read(xboardUserProvider.notifier);
              // 先关闭对话框
              if (context.mounted) {
                Navigator.of(context).pop();
              }
              // 清除错误状态
              userNotifier.clearTokenExpiredError();
              // 处理 Token 过期（清除数据）
              await userNotifier.handleTokenExpired();
              // 使用 go_router 导航到登录页（会清除所有路由）
              if (context.mounted) {
                context.go('/login');
              }
            },
            child: Text(appLocalizations.xboardRelogin),
          ),
        ],
      ),
    );
  }

  void _waitForGroupsAndStartTesting() {
    if (_hasStartedLatencyTesting) {
      return;
    }
    Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      try {
        final groups = ref.read(groupsProvider);
        if (groups.isNotEmpty && !_hasStartedLatencyTesting) {
          timer.cancel();
          _hasStartedLatencyTesting = true;
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              _performInitialLatencyTest();
            }
          });
        }
      } catch (e) {}
    });
  }

  void _performInitialLatencyTest() {
    if (!mounted) return;
    autoLatencyService.testCurrentNode();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        final userState = ref.read(xboardUserProvider);
        if (userState.isAuthenticated) {
          autoLatencyService.testCurrentGroupNodes();
        }
      }
    });
  }
}

/// 首页通用卡片（复刻原版：左侧渐变图标块 + 两行文案 + 右侧动作）
class _XbHomeCard extends StatelessWidget {
  final IconData icon;
  final List<Color> iconColors;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? child;

  const _XbHomeCard({
    required this.icon,
    required this.iconColors,
    required this.label,
    required this.value,
    this.trailing,
    this.onTap,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: XbDeco.card(),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: XbDeco.icon(iconColors[0], iconColors[1]),
                  child: Icon(icon, size: 19, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: XbColors.textSub,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: XbColors.text,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ],
              ],
            ),
            if (child != null) ...[
              const SizedBox(height: 12),
              child!,
            ],
          ],
        ),
      ),
    );
  }
}

/// 服务器卡：显示当前节点，点击进入节点（切换代理）页
class _XbHomeServerCard extends ConsumerWidget {
  const _XbHomeServerCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsProvider);
    final profile = ref.watch(currentProfileProvider);
    Group? group = groups.getGroup(profile?.currentGroupName ?? '');
    if (group == null && groups.isNotEmpty) group = groups.first;
    final running = ref.watch(runTimeProvider) != null;
    final nodeName = group?.now ?? '';
    final text = nodeName.isNotEmpty
        ? nodeName
        : (running
            ? context.xb('自动选择节点中', 'Selecting a server')
            : context.xb('连接后选择服务器', 'Connect to switch servers'));

    return _XbHomeCard(
      icon: Icons.public_rounded,
      iconColors: const [XbColors.brandSoft, XbColors.purple],
      label: context.xb('服务器', 'Server'),
      value: text,
      trailing: const Icon(Icons.chevron_right_rounded,
          size: 20, color: XbColors.textSub),
      onTap: () => context.push('/servers'),
    );
  }
}

/// 剩余流量卡：剩余/总量 + 进度条 + 有效期 + 手动更新订阅
class _XbHomeDataLeftCard extends ConsumerStatefulWidget {
  const _XbHomeDataLeftCard();

  @override
  ConsumerState<_XbHomeDataLeftCard> createState() =>
      _XbHomeDataLeftCardState();
}

class _XbHomeDataLeftCardState extends ConsumerState<_XbHomeDataLeftCard> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await ref.read(xboardUserProvider.notifier).refreshSubscriptionInfo();
      await globalState.appController.updateGroups();
    } catch (_) {
      // 失败提示由订阅态错误信息承载
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userInfoProvider);
    final remaining = user?.remainingTraffic ?? '--';
    final total = user?.totalTraffic ?? '--';
    final percent = ((user?.usagePercentage ?? 0) / 100).clamp(0.0, 1.0);
    final expiredAt = user?.expiredAt;
    final validUntil = expiredAt == null
        ? context.xb('长期有效', 'No Expiry')
        : '${expiredAt.year}-${expiredAt.month.toString().padLeft(2, '0')}-${expiredAt.day.toString().padLeft(2, '0')}';

    return _XbHomeCard(
      icon: Icons.pie_chart_rounded,
      iconColors: const [XbColors.blue, XbColors.brand],
      label: context.xb('剩余流量', 'Data Left'),
      value: '$remaining / $total',
      trailing: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _refresh,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Center(
            child: _refreshing
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(XbColors.textSub),
                    ),
                  )
                : const Icon(Icons.refresh_rounded,
                    size: 18, color: XbColors.textSub),
          ),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: percent.toDouble(),
                    minHeight: 6,
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(XbColors.ok),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.xb('有效期至', 'Valid Until'),
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: XbColors.textSub,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    validUntil,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: XbColors.text,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 连接模式卡：显示当前模式，点击进入连接模式页
class _XbHomeModeCard extends ConsumerWidget {
  const _XbHomeModeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tun = ref.watch(patchClashConfigProvider.select((s) => s.tun.enable));
    final vpnEnabled = ref.watch(vpnSettingProvider.select((s) => s.enable));
    final systemProxy =
        ref.watch(networkSettingProvider.select((s) => s.systemProxy));

    final String mode;
    if (tun || vpnEnabled) {
      mode = context.xb('VPN 模式', 'VPN mode');
    } else if (systemProxy) {
      mode = context.xb('系统代理', 'System proxy');
    } else {
      mode = context.xb('仅本地端口', 'Local port only');
    }

    return _XbHomeCard(
      icon: Icons.settings_input_component_rounded,
      iconColors: const [XbColors.brandSoft, XbColors.purple],
      label: context.xb('连接模式', 'Connection Mode'),
      value: mode,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.xb('更改', 'Change'),
            style: const TextStyle(fontSize: 12, color: XbColors.textSub),
          ),
          const Icon(Icons.chevron_right_rounded,
              size: 18, color: XbColors.textSub),
        ],
      ),
      onTap: () => context.push('/connection-mode'),
    );
  }
}

/// 上下行卡：实时速率 + 累计流量
class _XbHomeSpeedCard extends ConsumerWidget {
  const _XbHomeSpeedCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(totalTrafficProvider);
    final traffics = ref.watch(trafficsProvider);
    final last = traffics.length == 0 ? null : traffics[traffics.length - 1];

    String speedOf(int? value) {
      if (value == null || value <= 0) return '0 B/s';
      return '${TrafficValue(value: value).shortShow}/s';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: XbDeco.card(),
      child: Row(
        children: [
          Expanded(
            child: _XbSpeedColumn(
              icon: Icons.arrow_upward_rounded,
              color: XbColors.brandSoft,
              speed: speedOf(last?.up.value),
              label: context.xb('上传', 'Upload'),
              totalText: '${context.xb('累计', 'Total')} ${total.up.shortShow}',
            ),
          ),
          Container(
            width: 1,
            height: 34,
            color: Colors.white.withValues(alpha: 0.07),
          ),
          Expanded(
            child: _XbSpeedColumn(
              icon: Icons.arrow_downward_rounded,
              color: XbColors.blue,
              speed: speedOf(last?.down.value),
              label: context.xb('下载', 'Download'),
              totalText: '${context.xb('累计', 'Total')} ${total.down.shortShow}',
            ),
          ),
        ],
      ),
    );
  }
}

class _XbSpeedColumn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String speed;
  final String label;
  final String totalText;

  const _XbSpeedColumn({
    required this.icon,
    required this.color,
    required this.speed,
    required this.label,
    required this.totalText,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: XbDeco.icon(
            color.withValues(alpha: 0.9),
            color.withValues(alpha: 0.55),
            radius: 10,
          ),
          child: Icon(icon, size: 15, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                speed,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: XbColors.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$label · $totalText',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: XbColors.textSub,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// TUN 开关卡（用我们自己的绿/灰胶囊开关）
class _XbHomeTunCard extends ConsumerWidget {
  const _XbHomeTunCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tunEnabled =
        ref.watch(patchClashConfigProvider.select((s) => s.tun.enable));
    final vpnEnabled = ref.watch(vpnSettingProvider.select((s) => s.enable));
    final enabled = tunEnabled || vpnEnabled;

    Future<void> onChanged(bool value) async {
      ref
          .read(patchClashConfigProvider.notifier)
          .updateState((s) => s.copyWith.tun(enable: value));
      ref
          .read(vpnSettingProvider.notifier)
          .updateState((s) => s.copyWith(enable: value));
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: XbDeco.card(),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: XbDeco.icon(
              enabled ? XbColors.ok : const Color(0xFF3A4166),
              enabled ? const Color(0xFF12A05C) : const Color(0xFF2C3358),
            ),
            child:
                const Icon(Icons.shield_rounded, size: 19, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'TUN',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: XbColors.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  enabled
                      ? context.xb('已开启 · 所有应用走代理', 'On · all apps proxied')
                      : context.xb(
                          '未开启 · 仅浏览器/系统代理', 'Off · browser/system proxy only'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: XbColors.textSub,
                  ),
                ),
              ],
            ),
          ),
          XbSwitch(value: enabled, onChanged: onChanged),
        ],
      ),
    );
  }
}
