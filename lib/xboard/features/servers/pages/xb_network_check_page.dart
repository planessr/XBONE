import 'dart:async';
import 'dart:io';

import 'package:fl_clash/clash/clash.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_region.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'package:fl_clash/xboard/xboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 网络检测：本机网络、订阅链路、内核端口、经节点出网、各地区节点可用性
class XbNetworkCheckPage extends ConsumerStatefulWidget {
  const XbNetworkCheckPage({super.key});

  @override
  ConsumerState<XbNetworkCheckPage> createState() => _XbNetworkCheckPageState();
}

class _XbCheckItem {
  final String label;
  final bool? ok;
  final String detail;

  const _XbCheckItem(this.label, this.ok, this.detail);
}

class _XbRegionResult {
  final String nodeName;
  final String regionLabel;
  final String flag;
  final int? delay;
  final bool current;

  const _XbRegionResult({
    required this.nodeName,
    required this.regionLabel,
    required this.flag,
    required this.delay,
    required this.current,
  });
}

class _XbNetworkCheckPageState extends ConsumerState<XbNetworkCheckPage> {
  bool _running = false;
  bool _done = false;
  List<_XbCheckItem> _local = const [];
  List<_XbCheckItem> _proxy = const [];
  List<_XbRegionResult> _regions = const [];
  String? _summary;

  Future<void> _run() async {
    if (_running) return;
    setState(() {
      _running = true;
      _done = false;
      _local = const [];
      _proxy = const [];
      _regions = const [];
      _summary = null;
    });

    final local = <_XbCheckItem>[];
    final proxy = <_XbCheckItem>[];

    // 1. 访问国内网站
    final baidu = await _http('https://www.baidu.com', timeout: 6);
    local.add(_XbCheckItem(
      context.xb('访问国内网站', 'Domestic websites'),
      baidu != null,
      baidu != null ? context.xb('正常', 'OK') : context.xb('失败', 'Failed'),
    ));

    // 2. 本地 DNS
    String dnsDetail = context.xb('失败', 'Failed');
    bool dnsOk = false;
    try {
      final addrs = await InternetAddress.lookup('www.baidu.com')
          .timeout(const Duration(seconds: 5));
      dnsOk = addrs.isNotEmpty;
      if (dnsOk) {
        dnsDetail = context.xb('正常', 'OK');
      }
    } catch (_) {}

    // 3/4/7. 订阅域名解析、连通性
    final profileUrl = ref.read(currentProfileProvider)?.url ?? '';
    final host =
        profileUrl.isEmpty ? '' : (Uri.tryParse(profileUrl)?.host ?? '');
    String serverLookupDetail = context.xb('未配置订阅', 'No subscription');
    bool serverLookupOk = false;
    if (host.isNotEmpty) {
      try {
        final addrs = await InternetAddress.lookup(host)
            .timeout(const Duration(seconds: 5));
        serverLookupOk = addrs.isNotEmpty;
        serverLookupDetail = serverLookupOk
            ? context.xb('正常', 'OK')
            : context.xb('失败', 'Failed');
      } catch (_) {
        serverLookupDetail = context.xb('失败', 'Failed');
      }
    }

    _HttpResult? serverResp;
    if (profileUrl.isNotEmpty) {
      serverResp = await _http(profileUrl, timeout: 8);
    }

    // 5. 系统时间
    final serverDate = baidu?.serverDate ?? serverResp?.serverDate;
    String timeDetail = context.xb('未取到时间', 'No data');
    bool? timeOk;
    if (serverDate != null) {
      final skew = DateTime.now().difference(serverDate).inSeconds.abs();
      timeOk = skew <= 300;
      timeDetail = timeOk
          ? context.xb('正常', 'OK')
          : context.xb('偏差 $skew 秒', 'Off by ${skew}s');
    }

    // 6/1. 本机内部连接 / 内核代理端口
    final mixedPort = ref.read(patchClashConfigProvider).mixedPort;
    final portDelay = await _tcp('127.0.0.1', mixedPort);
    final localPortOk = portDelay != null;

    // 8. 套餐
    final user = ref.read(userInfoProvider);
    String planDetail;
    bool planOk;
    if (user == null) {
      planDetail = context.xb('未登录', 'Not signed in');
      planOk = false;
    } else if (user.expiredAt != null &&
        user.expiredAt!.isBefore(DateTime.now())) {
      planDetail = context.xb('已过期', 'Expired');
      planOk = false;
    } else {
      planDetail = context.xb('正常', 'OK');
      planOk = true;
    }

    local
      ..add(_XbCheckItem(
        context.xb('本地 DNS', 'Local DNS'),
        dnsOk,
        dnsDetail,
      ))
      ..add(_XbCheckItem(
        context.xb('查找我们的服务器', 'Resolve our servers'),
        serverLookupOk,
        serverLookupDetail,
      ))
      ..add(_XbCheckItem(
        context.xb('连接我们的服务器', 'Reach our servers'),
        serverResp != null,
        serverResp != null
            ? (serverLookupOk
                ? context.xb('都能连上', 'Connected')
                : context.xb('能连上', 'Connected'))
            : context.xb('连不上', 'Failed'),
      ))
      ..add(_XbCheckItem(
        context.xb('系统时间', 'System time'),
        timeOk,
        timeDetail,
      ))
      ..add(_XbCheckItem(
        context.xb('本机内部连接', 'Local internal access'),
        localPortOk,
        localPortOk ? context.xb('正常', 'OK') : context.xb('失败', 'Failed'),
      ))
      ..add(_XbCheckItem(
        context.xb('订阅服务器', 'Subscription server'),
        serverResp != null,
        serverResp != null
            ? context.xb('正常', 'OK')
            : context.xb('失败', 'Failed'),
      ))
      ..add(_XbCheckItem(
        context.xb('套餐', 'Plan'),
        planOk,
        planDetail,
      ));

    // 代理上网
    proxy.add(_XbCheckItem(
      context.xb('内核代理端口', 'Core proxy port'),
      localPortOk,
      localPortOk ? context.xb('正常', 'OK') : context.xb('未监听', 'Not listening'),
    ));

    final proxied = localPortOk
        ? await _http(
            'https://www.gstatic.com/generate_204',
            proxyPort: mixedPort,
            timeout: 8,
          )
        : null;
    proxy.add(_XbCheckItem(
      context.xb('经节点访问外网', 'Through server to internet'),
      proxied != null,
      proxied != null ? '${proxied.ms} ms' : context.xb('失败', 'Failed'),
    ));

    if (!mounted) return;
    setState(() {
      _local = local;
      _proxy = proxy;
    });

    // 各地区节点
    final regions = await _testRegions();
    if (!mounted) return;
    final allOk = !local.any((item) => item.ok == false) &&
        !proxy.any((item) => item.ok == false);
    setState(() {
      _regions = regions;
      _running = false;
      _done = true;
      _summary = allOk
          ? context.xb(
              '一切正常：你的网络和我们的节点都没问题。个别网站或 App 打不开的话，换个地区的节点试试。',
              'All good: your network and our servers are fine.',
            )
          : context.xb(
              '有项目没通过，按上面标红的那几项排查；多数情况是本地网络或节点被墙。',
              'Something failed. Check the red items above.',
            );
    });
  }

  Future<List<_XbRegionResult>> _testRegions() async {
    final groups = ref.read(groupsProvider);
    final mainGroup = groups.firstWhere(
      (group) => group.type == GroupType.Selector,
      orElse: () => groups.isEmpty
          ? const Group(type: GroupType.Selector, name: '')
          : groups.first,
    );
    final currentName = mainGroup.now ?? '';
    final currentRegion =
        currentName.isEmpty ? '' : XbRegion.of(currentName).label;

    final testUrl = await ConfigFileLoaderHelper.getLatencyTestUrl();
    final seen = <String>{};
    final results = <_XbRegionResult>[];

    for (final group in groups) {
      if (group.type == GroupType.Selector) continue;
      final region = XbRegion.of(group.name);
      if (region.label.isEmpty) continue;
      final nodeName = (group.now?.isNotEmpty ?? false)
          ? group.now!
          : (group.all.isEmpty ? '' : group.all.first.name);
      if (nodeName.isEmpty || !seen.add(nodeName)) continue;

      int? value;
      try {
        final delay = await clashCore
            .getDelay(testUrl, nodeName)
            .timeout(const Duration(seconds: 6));
        value = delay.value;
      } catch (_) {
        value = -1;
      }
      results.add(_XbRegionResult(
        nodeName: nodeName,
        regionLabel: region.label,
        flag: region.flag,
        delay: value,
        current: region.label == currentRegion,
      ));
    }
    return results;
  }

  Future<_HttpResult?> _http(
    String url, {
    int? proxyPort,
    int timeout = 6,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = Duration(seconds: timeout)
      ..badCertificateCallback = (_, __, ___) => true;
    if (proxyPort != null) {
      client.findProxy = (uri) => 'PROXY 127.0.0.1:$proxyPort';
    }
    final stopwatch = Stopwatch()..start();
    try {
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(Duration(seconds: timeout));
      request.headers.set(HttpHeaders.userAgentHeader, 'XBONE/2.6.1');
      final response =
          await request.close().timeout(Duration(seconds: timeout));
      await response.drain<void>();
      return _HttpResult(
        status: response.statusCode,
        ms: stopwatch.elapsedMilliseconds,
        serverDate: response.headers.date,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<int?> _tcp(String host, int port) async {
    final stopwatch = Stopwatch()..start();
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 4),
      );
      socket.destroy();
      return stopwatch.elapsedMilliseconds;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  Widget build(BuildContext context) {
    return XbScaffold(
      child: Column(
        children: [
          XbHeader(
            title: context.xb('网络检测', 'Network Diagnostics'),
            trailing: _running
                ? const Padding(
                    padding: EdgeInsets.only(right: 10),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(XbColors.textSub),
                      ),
                    ),
                  )
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _run,
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: XbDeco.pill(),
                      child: Text(
                        _done
                            ? context.xb('重新检测', 'Re-run')
                            : context.xb('检测', 'Run'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: XbColors.text,
                        ),
                      ),
                    ),
                  ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbNotice(
                  text: context.xb(
                    '连不上时用它查原因：看看是你的网络有问题，还是我们的节点有问题。',
                    'Use this when something will not connect: check whether the problem is your network or our servers.',
                  ),
                ),
                if (_done && _summary != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: XbDeco.card(
                      color: XbColors.ok.withValues(alpha: 0.10),
                      border: XbColors.ok.withValues(alpha: 0.30),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.fact_check_rounded,
                            size: 18, color: XbColors.ok),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _summary!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: XbColors.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_regions.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  XbSectionTitle(context.xb('各地区节点', 'Servers by region')),
                  const SizedBox(height: 10),
                  for (final region in _regions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: XbDeco.card(
                          border: (region.delay != null && region.delay! > 0)
                              ? XbColors.ok.withValues(alpha: 0.22)
                              : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '${region.regionLabel}${context.xb('节点', '')}',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: XbColors.text,
                                  ),
                                ),
                                const Spacer(),
                                if (region.current)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 3),
                                    decoration: BoxDecoration(
                                      gradient: XbColors.brandGradient,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      context.xb('当前', 'In use'),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${region.flag} ${region.nodeName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: XbColors.textSub,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  (region.delay != null && region.delay! > 0)
                                      ? Icons.check_circle_rounded
                                      : Icons.cancel_rounded,
                                  size: 16,
                                  color: (region.delay != null &&
                                          region.delay! > 0)
                                      ? XbColors.ok
                                      : XbColors.danger,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  context.xb('能不能用', 'Usable'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: XbColors.text,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  (region.delay != null && region.delay! > 0)
                                      ? '${context.xb('能用', 'OK')} · ${region.delay} ms'
                                      : context.xb('不可用', 'Unavailable'),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: (region.delay != null &&
                                            region.delay! > 0)
                                        ? XbColors.ok
                                        : XbColors.danger,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                if (_local.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  XbSectionTitle(context.xb('你的网络', 'Your network')),
                  const SizedBox(height: 10),
                  _CheckList(items: _local),
                ],
                if (_proxy.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  XbSectionTitle(context.xb('代理上网', 'Proxy')),
                  const SizedBox(height: 10),
                  _CheckList(items: _proxy),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckList extends StatelessWidget {
  final List<_XbCheckItem> items;

  const _CheckList({required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: XbDeco.card(),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Icon(
                    items[i].ok == null
                        ? Icons.help_rounded
                        : items[i].ok!
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                    size: 16,
                    color: items[i].ok == null
                        ? XbColors.textDim
                        : items[i].ok!
                            ? XbColors.ok
                            : XbColors.danger,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      items[i].label,
                      style: const TextStyle(
                        fontSize: 12.8,
                        color: XbColors.text,
                      ),
                    ),
                  ),
                  Text(
                    items[i].detail,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color:
                          items[i].ok == false ? XbColors.danger : XbColors.ok,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HttpResult {
  final int status;
  final int ms;
  final DateTime? serverDate;

  const _HttpResult({
    required this.status,
    required this.ms,
    this.serverDate,
  });
}
