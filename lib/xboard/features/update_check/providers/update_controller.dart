import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/update_entry.dart';
import '../services/apk_updater.dart';
import '../services/update_repository.dart';

class UpdatePageState {
  final bool loading;
  final String? error;
  final UpdateManifest? manifest;
  final bool downloading;
  final double progress;
  final String? downloadedPath;
  final String? downloadError;
  final bool installing;

  const UpdatePageState({
    this.loading = true,
    this.error,
    this.manifest,
    this.downloading = false,
    this.progress = 0,
    this.downloadedPath,
    this.downloadError,
    this.installing = false,
  });

  bool get checked => manifest != null;

  UpdateEntry? get latest => manifest?.latest;

  List<UpdateEntry> get entries => manifest?.history ?? const [];

  UpdatePageState copyWith({
    bool? loading,
    String? error,
    UpdateManifest? manifest,
    bool? downloading,
    double? progress,
    String? downloadedPath,
    String? downloadError,
    bool? installing,
  }) {
    return UpdatePageState(
      loading: loading ?? this.loading,
      error: error,
      manifest: manifest ?? this.manifest,
      downloading: downloading ?? this.downloading,
      progress: progress ?? this.progress,
      downloadedPath: downloadedPath ?? this.downloadedPath,
      downloadError: downloadError,
      installing: installing ?? this.installing,
    );
  }
}

class UpdateController extends StateNotifier<UpdatePageState> {
  final UpdateRepository _repository;
  final ApkUpdater _apk = ApkUpdater();
  CancelToken? _cancelToken;

  UpdateController(this._repository) : super(const UpdatePageState());

  Future<void> load() async {
    state = state.copyWith(loading: true, error: null);
    try {
      final manifest = await _repository.load();
      if (manifest.latest == null && manifest.history.length <= 1) {
        // 服务器给的是空清单：当成失败，别让它冒充“已是最新”
        state = state.copyWith(
          loading: false,
          error: '服务器清单为空（latest 缺失）',
        );
        return;
      }
      state = state.copyWith(loading: false, manifest: manifest);
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  Future<void> download() async {
    final url = state.manifest?.downloadUrl;
    if (url == null || url.isEmpty) {
      state = state.copyWith(downloadError: 'missing download url');
      return;
    }
    _cancelToken = CancelToken();
    state = state.copyWith(
      downloading: true,
      progress: 0,
      downloadError: null,
    );
    try {
      final path = await _apk.download(
        url,
        cancelToken: _cancelToken,
        onProgress: (received, total) {
          if (total <= 0) return;
          state = state.copyWith(progress: received / total);
        },
      );
      state = state.copyWith(
        downloading: false,
        progress: 1,
        downloadedPath: path,
      );
      await install();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        state = state.copyWith(downloading: false, progress: 0);
        return;
      }
      state = state.copyWith(
        downloading: false,
        downloadError: e.message ?? e.type.name,
      );
    } catch (e) {
      state = state.copyWith(downloading: false, downloadError: e.toString());
    }
  }

  Future<void> install() async {
    final path = state.downloadedPath;
    if (path == null) return;
    if (!await _apk.canInstall()) {
      await _apk.openInstallPermissionSettings();
      state = state.copyWith(
        downloadError: 'permission',
      );
      return;
    }
    state = state.copyWith(installing: true, downloadError: null);
    try {
      await _apk.install(path);
      state = state.copyWith(installing: false);
    } catch (e) {
      state = state.copyWith(installing: false, downloadError: e.toString());
    }
  }

  void cancel() {
    _cancelToken?.cancel();
    _cancelToken = null;
    state = state.copyWith(downloading: false, progress: 0);
  }
}

final updateControllerProvider =
    StateNotifierProvider<UpdateController, UpdatePageState>((ref) {
  return UpdateController(ref.watch(updateRepositoryProvider));
});
