import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fl_clash/xboard/core/core.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

final _logger = FileLogger('apk_updater.dart');

/// APK 下载 + 拉起系统安装器（Android）
class ApkUpdater {
  static const _channel = MethodChannel('app');

  String? _apkPath;

  String? get apkPath => _apkPath;

  /// 已下载好的 APK 路径（用于「安装」按钮复用）
  void rememberPath(String path) => _apkPath = path;

  Future<String> download(
    String url, {
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    Directory targetDir;
    if (Platform.isAndroid) {
      final dir = await getApplicationSupportDirectory();
      targetDir = Directory('${dir.path}/update');
    } else {
      // 桌面端放到「下载」目录，用户能自己找到安装包
      Directory? down;
      try {
        down = await getDownloadsDirectory();
      } catch (_) {
        down = null;
      }
      down ??= await getApplicationSupportDirectory();
      targetDir = Directory('${down.path}/XBONE');
    }
    if (!targetDir.existsSync()) {
      targetDir.createSync(recursive: true);
    }
    final name = url.split('?').first.split('/').last;
    final lower = name.toLowerCase();
    const desktopExt = ['.zip', '.exe', '.msi', '.dmg', '.pkg', '.deb', '.rpm', '.appimage'];
    final hasExt = lower.endsWith('.apk') || desktopExt.any(lower.endsWith);
    final fallback = Platform.isAndroid ? 'xbone-update.apk' : 'xbone-update.zip';
    final safeName = hasExt ? name : fallback;
    final file = File('${targetDir.path}/$safeName');
    if (file.existsSync()) {
      file.deleteSync();
    }
    _logger.info('下载 APK: $url -> ${file.path}');
    final dio = Dio();
    await dio.download(
      url,
      file.path,
      cancelToken: cancelToken,
      deleteOnError: true,
      options: Options(
        receiveTimeout: const Duration(minutes: 10),
        sendTimeout: const Duration(seconds: 20),
        headers: {'Accept': 'application/octet-stream'},
        followRedirects: true,
        maxRedirects: 8,
      ),
      onReceiveProgress: onProgress,
    );
    final minBytes = Platform.isAndroid ? 1024 * 1024 : 64 * 1024;
    if (!file.existsSync() || file.lengthSync() < minBytes) {
      throw Exception('下载的安装包不完整');
    }
    _apkPath = file.path;
    return file.path;
  }

  Future<bool> install(String path) async {
    if (Platform.isAndroid) {
      final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
      return ok ?? false;
    }
    // 桌面端：能直接跑的安装器就跑，压缩包就打开所在目录
    final lower = path.toLowerCase();
    try {
      if (Platform.isWindows) {
        if (lower.endsWith('.exe') || lower.endsWith('.msi')) {
          await Process.start(path, const [], mode: ProcessStartMode.detached);
        } else {
          await Process.start('explorer.exe', ['/select,', path]);
        }
      } else if (Platform.isMacOS) {
        if (lower.endsWith('.dmg') || lower.endsWith('.pkg')) {
          await Process.start('open', [path]);
        } else {
          await Process.start('open', ['-R', path]);
        }
      } else {
        if (lower.endsWith('.appimage') || lower.endsWith('.deb') || lower.endsWith('.rpm')) {
          await Process.start('xdg-open', [path]);
        } else {
          await Process.start('xdg-open', [File(path).parent.path]);
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> canInstall() async {
    if (!Platform.isAndroid) return true;
    final ok = await _channel.invokeMethod<bool>('canInstallPackages');
    return ok ?? true;
  }

  Future<void> openInstallPermissionSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod('openInstallPermissionSettings');
  }
}
