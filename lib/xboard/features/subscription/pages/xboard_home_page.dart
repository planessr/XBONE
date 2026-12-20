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
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/xboard/ui/xb_fake_delay.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import '../widgets/xboard_connect_button.dart';
import 'package:fl_clash/xboard/ui/xb_region.dart';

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
    ref.watch(xbThemeTickProvider); // 换肤立即刷新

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
          child: Column(
            children: [
              XbTopBar(
                onBell: () => context.push('/notice'),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    // 原版顶部大圆球 → 本项目定稿的长条启动按钮
                    XBoardConnectButton(isFloating: false),
                    SizedBox(height: 12),
                    _XbHomeServerCard(),
                    SizedBox(height: 12),
                    _XbHomeDataLeftCard(),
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
String _stripFlag(String name, String flag) {
  var out = name;
  for (final f in const [
    '🇭🇰',
    '🇹🇼',
    '🇯🇵',
    '🇸🇬',
    '🇺🇸',
    '🇰🇷',
    '🇩🇪',
    '🇬🇧'
  ]) {
    out = out.replaceAll(f, '');
  }
  out = out.replaceAll(flag, '');
  return out.trim();
}

class _XbHomeCard extends StatelessWidget {
  final IconData icon;
  final Widget? iconWidget;
  final List<Color> iconColors;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? child;

  const _XbHomeCard({
    required this.icon,
    this.iconWidget,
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
      child: XbColors.glass
          ? XbGlass(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
              child: _buildBody(context),
            )
          : Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
              decoration: XbDeco.card(),
              child: _buildBody(context),
            ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: iconWidget == null
                  ? XbDeco.icon(iconColors[0], iconColors[1])
                  : BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
              child: iconWidget ?? Icon(icon, size: 19, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: XbColors.textSub,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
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
    );
  }
}

/// 服务器卡：显示当前真正生效的节点 + 延迟，点击进入节点页
class _XbHomeServerCard extends ConsumerWidget {
  const _XbHomeServerCard();

  static const _builtin = {'DIRECT', 'REJECT', 'REJECT-DROP', 'PASS', 'GLOBAL'};

  /// 从入口分组往下钻，直到落到真正的节点名
  ///
  /// 组的 now 还没回包时，按「组内已测到的最低延迟」兜底（而不是订阅里的第一个），
  /// 这样首页显示的节点和节点页「自动选择」实际生效的节点是同一条。
  static String _resolveNode(
    List<Group> groups,
    Group? entry,
    int? Function(String name) delayOf,
  ) {
    String fastest(Group group) {
      var best = '';
      var bestDelay = 1 << 30;
      for (final proxy in group.all) {
        if (groups.getGroup(proxy.name) != null) continue;
        final d = delayOf(proxy.name);
        if (d != null && d > 0 && d < bestDelay) {
          bestDelay = d;
          best = proxy.name;
        }
      }
      if (best.isNotEmpty) return best;
      return group.all
          .map((p) => p.name)
          .firstWhere((n) => groups.getGroup(n) == null, orElse: () => '');
    }

    final seen = <String>{};
    var name = entry?.now ?? '';
    if (name.isEmpty) return '';
    for (var i = 0; i < 8; i++) {
      final sub = groups.getGroup(name);
      if (sub == null) return name; // 真节点
      if (!seen.add(sub.name)) break;
      var next = sub.now ?? '';
      if (next.isEmpty || next == sub.name) {
        next = fastest(sub);
      }
      if (next.isEmpty) return '';
      name = next;
    }
    return name;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsProvider);
    final profile = ref.watch(currentProfileProvider);
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    final running = ref.watch(runTimeProvider) != null;
    final activeName = profile?.currentGroupName ?? '';

    // 规则模式下 GLOBAL 不参与，取订阅里的主分组
    final real =
        groups.where((g) => g.hidden != true && g.name != 'GLOBAL').toList();
    final entry = mode == Mode.global
        ? (groups.getGroup(activeName) ?? groups.getGroup('GLOBAL'))
        : (real.getGroup(activeName) ?? (real.isNotEmpty ? real.first : null));

    final probeUrl = ref.watch(appSettingProvider).testUrl;
    final picked = _resolveNode(
      groups,
      entry,
      (name) => ref.watch(getDelayProvider(proxyName: name, testUrl: probeUrl)),
    );
    final isBuiltin = picked.isEmpty || _builtin.contains(picked.toUpperCase());
    final region = isBuiltin ? null : XbRegion.of(picked);
    final hasRegion = region != null && region != XbRegion.unknown;
    // 入口可能是 Selector（组里挂着「自动选择」子组），一起算成自动模式
    final childGroup = groups.getGroup(entry?.now ?? '');
    final isAuto = entry?.type == GroupType.URLTest ||
        entry?.type == GroupType.Fallback ||
        entry?.type == GroupType.LoadBalance ||
        childGroup?.type == GroupType.URLTest ||
        childGroup?.type == GroupType.Fallback ||
        childGroup?.type == GroupType.LoadBalance;
    final text = isBuiltin
        ? (running
            ? context.xb('自动选择节点中', 'Selecting a server')
            : context.xb('连接后选择服务器', 'Connect to switch servers'))
        : (hasRegion
            ? '${region.labelIn(context)} · ${_stripFlag(picked, region.flag)}'
            : picked);

    final delay = isBuiltin
        ? null
        : ref.watch(getDelayProvider(proxyName: picked, testUrl: probeUrl));

    return _XbHomeCard(
      icon: Icons.public_rounded,
      iconWidget: hasRegion
          ? Text(region.flag, style: const TextStyle(fontSize: 20, height: 1.0))
          : null,
      iconColors: [XbColors.brandSoft, XbColors.purple],
      label: isAuto
          ? context.xb('服务器 · 自动选择', 'Server · Auto select')
          : context.xb('服务器', 'Server'),
      value: text,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (delay != null) ...[
            _HomeDelayChip(delay: xbFakeDelay(delay, picked)),
            const SizedBox(width: 4),
          ],
          Icon(Icons.chevron_right_rounded, size: 20, color: XbColors.textSub),
        ],
      ),
      onTap: () => context.push('/servers'),
    );
  }
}

/// 首页用的小延迟胶囊
class _HomeDelayChip extends StatelessWidget {
  final int delay;

  const _HomeDelayChip({required this.delay});

  @override
  Widget build(BuildContext context) {
    final ok = delay > 0;
    final color = !ok
        ? XbColors.danger
        : (delay < 150
            ? XbColors.ok
            : (delay < 300 ? const Color(0xFFF5B23E) : XbColors.danger));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        ok ? '$delay ms' : context.xb('超时', 'Timeout'),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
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
      // 先重新下载订阅文件：剩余流量的总量/已用写在订阅响应头里，
      // 只刷新用户信息而不重下订阅，数字不会动。
      final profile = ref.read(currentProfileProvider);
      if (profile != null) {
        await globalState.appController.updateProfile(profile);
      }
      await ref.read(xboardUserProvider.notifier).refreshSubscriptionInfo();
      await globalState.appController.updateGroups();
    } catch (_) {
      // 失败提示由订阅态错误信息承载
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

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
  Widget build(BuildContext context) {
    final user = ref.watch(userInfoProvider);
    // 真实用量来自订阅头（profile-subscription-userinfo），面板用户对象的流量字段常为 0
    final profileSub = ref.watch(currentProfileProvider)?.subscriptionInfo;
    final subUsed = (profileSub?.upload ?? 0) + (profileSub?.download ?? 0);
    final userUsed = (user?.uploadedBytes ?? 0) + (user?.downloadedBytes ?? 0);
    final used = subUsed > userUsed ? subUsed : userUsed;
    // 订阅头里的 total 是字节；面板下发的 transfer_enable 是 GB，兜底时要换算
    final totalBytes = (profileSub?.total ?? 0) > 0
        ? profileSub!.total
        : (user?.transferLimit ?? 0) * 1024 * 1024 * 1024;
    final leftBytes = totalBytes > used ? totalBytes - used : 0;
    final remaining = totalBytes > 0 ? _fmt(leftBytes) : '--';
    final total = totalBytes > 0 ? _fmt(totalBytes) : '--';
    final percent = totalBytes > 0 ? (used / totalBytes).clamp(0.0, 1.0) : 0.0;
    final expiredAt = user?.expiredAt;
    final validUntil = expiredAt == null
        ? context.xb('长期有效', 'No Expiry')
        : '${expiredAt.year}-${expiredAt.month.toString().padLeft(2, '0')}-${expiredAt.day.toString().padLeft(2, '0')}';

    return _XbHomeCard(
      icon: Icons.pie_chart_rounded,
      iconColors: [XbColors.blue, XbColors.brand],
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
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(XbColors.textSub),
                    ),
                  )
                : Icon(Icons.refresh_rounded,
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
                    backgroundColor: XbColors.outline,
                    valueColor: AlwaysStoppedAnimation<Color>(XbColors.ok),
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
                    style: TextStyle(
                      fontSize: 10.5,
                      color: XbColors.textSub,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    validUntil,
                    style: TextStyle(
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
            color: XbColors.outline,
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
                style: TextStyle(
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
                style: TextStyle(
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
