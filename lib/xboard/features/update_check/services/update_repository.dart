import 'dart:convert';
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

  const UpdateManifest({
    required this.currentVersion,
    required this.history,
    this.latest,
    this.downloadUrl,
    this.force = false,
  });

  bool get hasUpdate {
    final l = latest;
    if (l == null) return false;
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
          publishedAt: XbBuild.builtAt,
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
      final manifest = await _fetchRemote(version);
      await prefs.setString(
        UpdateManifest._cacheKey,
        jsonEncode(manifest.toJson()),
      );
      return manifest.mergeCurrent(version);
    } catch (e) {
      _logger.warning('拉取更新清单失败，回退本地缓存: $e');
      if (cached != null) return cached.mergeCurrent(version);
      rethrow;
    }
  }

  Future<UpdateManifest> _fetchRemote(String version) async {
    final sdk = await _ref.read(xboardSdkProvider.future);
    final builtAt = XbBuild.builtAt?.toUtc().toIso8601String() ?? '';
    final path =
        '/api/v1/xbone/update/manifest?os=$_os&arch=$_arch&build=${Uri.encodeComponent(version)}&built_at=${Uri.encodeComponent(builtAt)}&channel=stable';
    _logger.info('GET $path');
    final res = await sdk.httpService.getRequest(path);
    final data = res['data'];
    if (data is! Map) {
      throw Exception('malformed manifest');
    }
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
    // 后端命名可能是 arm64-v8a / amd64-setup 之类，按前缀兜底
    url ??= downloads.entries
        .where((e) => e.key.startsWith('$_os-'))
        .map((e) => e.value)
        .firstOrNull;
    url ??= downloads['$_os'];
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
