import 'update_entry.dart';

class UpdateCheckState {
  final bool isChecking;
  final bool hasUpdate;
  final String? currentVersion;
  final String? latestVersion;
  final String? updateUrl;
  final String? releaseNotes;
  final bool forceUpdate;
  final String? error;

  /// 历史更新列表（不含最新一条），每条只挂自己那次提交的说明。
  final List<UpdateEntry> history;

  const UpdateCheckState({
    this.isChecking = false,
    this.hasUpdate = false,
    this.currentVersion,
    this.latestVersion,
    this.updateUrl,
    this.releaseNotes,
    this.forceUpdate = false,
    this.error,
    this.history = const [],
  });

  UpdateCheckState copyWith({
    bool? isChecking,
    bool? hasUpdate,
    String? currentVersion,
    String? latestVersion,
    String? updateUrl,
    String? releaseNotes,
    bool? forceUpdate,
    String? error,
    List<UpdateEntry>? history,
  }) {
    return UpdateCheckState(
      isChecking: isChecking ?? this.isChecking,
      hasUpdate: hasUpdate ?? this.hasUpdate,
      currentVersion: currentVersion ?? this.currentVersion,
      latestVersion: latestVersion ?? this.latestVersion,
      updateUrl: updateUrl ?? this.updateUrl,
      releaseNotes: releaseNotes ?? this.releaseNotes,
      forceUpdate: forceUpdate ?? this.forceUpdate,
      error: error ?? this.error,
      history: history ?? this.history,
    );
  }
}
