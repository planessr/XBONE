import 'dart:convert';

import 'package:dio/dio.dart';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';
import 'package:fl_clash/xboard/core/build_info.dart';
import 'package:fl_clash/xboard/core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/update_entry.dart';

final _logger = FileLogger('update_repository.dart');

/// 远端更新清单
class UpdateManifest {
  final String currentVersion;
  final UpdateEntry? latest;
  final List<UpdateEntry> history;
  final String? downloadUrl;
  final bool force;

  /// 这份清单是什么时候从服务器拉到的；为空表示来自旧缓存
  final DateTime? fetchedAt;

  const UpdateManifest({
    required this.currentVersion,
    required this.history,
    this.latest,
    this.downloadUrl,
    this.force = false,
    this.fetchedAt,
  });

  bool get isFresh {
    final at = fetchedAt;
    if (at == null) return false;
    return DateTime.now().difference(at).inMinutes < 5;
  }

  bool get hasUpdate {
    final l = latest;
    if (l == null) return false;
    // 发布页按平台下发，latest.version 就是「本平台自己那个包」文件名里的构建哈希。
    // 只比这一个哈希：别的平台发版不会让本平台误报更新。
    final theirs = l.version.toLowerCase();
    final mine = XbBuild.hasHash ? XbBuild.hash.toLowerCase() : '';
    if (mine.isNotEmpty && RegExp(r'^[0-9a-f]{6,40}$').hasMatch(theirs)) {
      return mine != theirs;
    }
    if (l.version == currentVersion) return false;
    final builtAt = XbBuild.builtAt;
    if (builtAt != null && l.publishedAt != null) {
      return l.publishedAt!.isAfter(builtAt);
    }
    return l.version != currentVersion;
  }

  static const _cacheKey = 'xbone_update_manifest_v1';

  Map<String, dynamic> toJson() => {
        'current': currentVersion,
        'latest': latest?.toJson(),
        'history': history.map((e) => e.toJson()).toList(),
        'download': downloadUrl,
        'force': force,
        'fetched': fetchedAt?.toIso8601String(),
      };

  static UpdateManifest? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final latest = UpdateEntry.fromJson(raw['latest']);
    final history = <UpdateEntry>[];
    final rawHistory = raw['history'];
    if (rawHistory is List) {
      for (final item in rawHistory) {
        final e = UpdateEntry.fromJson(item);
        if (e != null) history.add(e);
      }
    }
    return UpdateManifest(
      currentVersion: '${raw['current'] ?? ''}',
      latest: latest,
      history: history,
      downloadUrl: raw['download']?.toString(),
      force: raw['force'] == true,
      fetchedAt: DateTime.tryParse('${raw['fetched'] ?? ''}'),
    );
  }

  UpdateManifest mergeCurrent(String currentVersion) {
    final entries = <UpdateEntry>[];
    final seen = <String>{};
    for (final e in history) {
      if (seen.add(e.version)) entries.add(e);
    }
    if (!seen.contains(currentVersion)) {
      entries.insert(
        0,
        UpdateEntry(
          version: currentVersion,
          publishedAt: XbBuild.builtAt?.toLocal(),
          notes: '',
        ),
      );
    }
    entries.sort((a, b) {
      if (a.version == currentVersion) return -1;
      if (b.version == currentVersion) return 1;
      final at = a.publishedAt;
      final bt = b.publishedAt;
      if (at == null || bt == null) return 0;
      return bt.compareTo(at);
    });
    return UpdateManifest(
      currentVersion: currentVersion,
      latest: latest,
      history: entries,
      downloadUrl: downloadUrl,
      force: force,
      fetchedAt: fetchedAt,
    );
  }
}

class UpdateRepository {
  final Ref _ref;

  UpdateRepository(this._ref);

  String get _os {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isWindows) return 'windows';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isLinux) return 'linux';
    return 'unknown';
  }

  String get _arch {
    if (Platform.isMacOS) {
      // Dart 的 Abi 在 macOS 上不暴露 const 值，用架构字符串判断
      return Platform.version.contains('arm64') ||
              (Platform.environment['HOSTTYPE'] ?? '').contains('arm')
          ? 'arm64'
          : 'amd64';
    }
    final abi = Abi.current();
    if (abi == Abi.androidArm64 ||
        abi == Abi.linuxArm64 ||
        abi == Abi.windowsArm64) {
      return 'arm64';
    }
    if (abi == Abi.androidX64 || abi == Abi.linuxX64 || abi == Abi.windowsX64) {
      return 'amd64';
    }
    if (abi == Abi.androidArm || abi == Abi.linuxArm) {
      return 'arm';
    }
    if (abi == Abi.androidIA32 ||
        abi == Abi.linuxIA32 ||
        abi == Abi.windowsIA32) {
      return 'arm';
    }
    return 'arm64';
  }

  Future<String> currentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return XbBuild.label(info.version);
  }

  Future<UpdateManifest> load({bool useCacheOnly = false}) async {
    final version = await currentVersion();
    final prefs = await SharedPreferences.getInstance();

    UpdateManifest? cached;
    final rawCache = prefs.getString(UpdateManifest._cacheKey);
    if (rawCache != null) {
      try {
        cached = UpdateManifest.fromJson(jsonDecode(rawCache));
      } catch (_) {}
    }
    if (useCacheOnly && cached != null) {
      return cached.mergeCurrent(version);
    }

    try {
      final manifest = await _fetchRemote(version).then(
        (m) => UpdateManifest(
          currentVersion: m.currentVersion,
          latest: m.latest,
          history: m.history,
          downloadUrl: m.downloadUrl,
          force: m.force,
          fetchedAt: DateTime.now(),
        ),
      );
      await prefs.setString(
        UpdateManifest._cacheKey,
        jsonEncode(manifest.toJson()),
      );
      return manifest.mergeCurrent(version);
    } catch (e) {
      _logger.warning('拉取更新清单失败: $e');
      // 只有刚拉到不久的缓存才能兜底；旧缓存会让页面假装“已是最新”
      if (cached != null && cached.isFresh) {
        _logger.info('使用 30 分钟内的缓存清单');
        return cached.mergeCurrent(version);
      }
      rethrow;
    }
  }

  /// 更新清单走独立 Dio：不继承面板 SDK 的代理/证书配置，
  /// 避免“面板代理没开时请求直接连不上”这种全盘失败。
  Future<UpdateManifest> _fetchRemote(String version) async {
    final builtAt = XbBuild.builtAt?.toUtc().toIso8601String() ?? '';
    final query =
        'os=$_os&arch=$_arch&build=${Uri.encodeComponent(version)}&built_at=${Uri.encodeComponent(builtAt)}&channel=stable';
    const hosts = <String>[
      'https://gly.xbone.fyi',
      'https://subscriberaddress.xbone.fyi',
      'https://wk.xbone.fyi',
    ];
    final dio = Dio(BaseOptions(
      responseType: ResponseType.json,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 20),
      headers: const {'Accept': 'application/json'},
      validateStatus: (code) => code != null && code < 500,
    ));
    final errors = <String>[];
    for (final host in hosts) {
      for (final path in <String>['/APP/manifest', '/api/v1/xbone/update/manifest?$query']) {
        final url = '$host$path';
        try {
          final res = await dio.get<dynamic>(url);
          final body = res.data;
          if (body is Map) {
            final map = Map<String, dynamic>.from(body);
            final manifest = _parse(map, version);
            if (manifest != null) {
              _logger.info('清单拉取成功: $url');
              return manifest;
            }
            errors.add('$url → 空清单(${map['code'] ?? ''})');
          } else {
            errors.add('$url → 非 JSON');
          }
        } catch (e) {
          errors.add('$url → $e');
        }
      }
    }
    throw Exception(errors.join(' | '));
  }

  UpdateManifest? _parse(Map<String, dynamic> res, String version) {
    var data = res['data'];
    if (data is! Map) {
      // 有的实现直接把清单放顶层
      data = res.containsKey('latest') ? res : null;
    }
    if (data is! Map) return null;
    // 空清单（没 latest 也没 history）是后端异常态，不能当真：既不能落盘，也不能当“已是最新”
    final rawHist = data['history'];
    final hasHist = rawHist is List && rawHist.isNotEmpty;
    if (data['latest'] == null && !hasHist) return null;
    final latestRaw = data['latest'];
    final latest = UpdateEntry.fromJson(latestRaw);
    final downloads = <String, String>{};
    if (latestRaw is Map && latestRaw['downloads'] is Map) {
      (latestRaw['downloads'] as Map).forEach((k, v) {
        downloads['$k'] = '$v';
      });
    }
    final history = <UpdateEntry>[];
    final rawHistory = data['history'];
    if (rawHistory is List) {
      for (final item in rawHistory) {
        final e = UpdateEntry.fromJson(item);
        if (e != null) history.add(e);
      }
    }
    String? url = downloads['$_os-$_arch'];
    url ??= downloads.entries
        .where((e) => e.key.startsWith('$_os-'))
        .map((e) => e.value)
        .firstOrNull;
    url ??= downloads[_os];
    url ??= downloads.isNotEmpty ? downloads.values.first : null;
    url ??= data['download_url']?.toString();
    return UpdateManifest(
      currentVersion: version,
      latest: latest,
      history: history,
      downloadUrl: url,
      force: data['force'] == true,
    );
  }
}

final updateRepositoryProvider =
    Provider<UpdateRepository>((ref) => UpdateRepository(ref));
