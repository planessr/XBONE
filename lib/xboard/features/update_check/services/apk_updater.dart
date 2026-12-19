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
    final dir = await getApplicationSupportDirectory();
    final targetDir = Directory('${dir.path}/update');
    if (!targetDir.existsSync()) {
      targetDir.createSync(recursive: true);
    }
    final name = url.split('?').first.split('/').last;
    final safeName =
        name.toLowerCase().endsWith('.apk') ? name : 'xbone-update.apk';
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
    if (!file.existsSync() || file.lengthSync() < 1024 * 1024) {
      throw Exception('下载的安装包不完整');
    }
    _apkPath = file.path;
    return file.path;
  }

  Future<bool> install(String path) async {
    if (!Platform.isAndroid) return false;
    final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
    return ok ?? false;
  }

  Future<bool> canInstall() async {
    if (!Platform.isAndroid) return false;
    final ok = await _channel.invokeMethod<bool>('canInstallPackages');
    return ok ?? true;
  }

  Future<void> openInstallPermissionSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod('openInstallPermissionSettings');
  }
}
