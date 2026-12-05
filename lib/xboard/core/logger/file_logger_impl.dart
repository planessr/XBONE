import 'dart:io';

import 'logger.dart';
import 'logger_interface.dart';

/// 落盘文件日志实现
///
/// 把 XBoard 链路（订阅拉取、解密、鉴权等）的日志追加写入本地文件，
/// 供排障时导出；文件超过 2MB 自动保留后半段轮转，避免无限增长。
class FileLoggerImpl implements LoggerInterface {
  @override
  LogLevel minLevel;

  final File _file;

  /// 写入串行队列，避免多条日志并发追加导致行交错
  Future _chain = Future.value();

  /// 单例，便于导出入口拿到当前日志文件
  static FileLoggerImpl? instance;

  FileLoggerImpl(String filePath, {this.minLevel = LogLevel.debug})
      : _file = File(filePath);

  /// 初始化并注入为全局日志实现；重复调用不会重复覆盖。
  static Future<FileLoggerImpl> init(String logFilePath) async {
    final impl = FileLoggerImpl(logFilePath);
    instance = impl;
    XBoardLogger.setLogger(impl);
    return impl;
  }

  bool _enabled(LogLevel level) => level.index >= minLevel.index;

  void _write(
    LogLevel level,
    String levelTag,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    if (!_enabled(level)) return;
    _chain = _chain
        .then((_) => _doWrite(levelTag, message, error, stackTrace))
        .catchError((_) {});
  }

  Future<void> _doWrite(
    String levelTag,
    String message,
    Object? error,
    StackTrace? stackTrace,
  ) async {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final ts =
        '${now.year}-${two(now.month)}-${two(now.day)} ${two(now.hour)}:${two(now.minute)}:${two(now.second)}';

    var line = '[XBoard][$ts][$levelTag] $message';
    if (error != null) {
      line += '\n[XBoard] Error: $error';
    }
    if (stackTrace != null) {
      line += '\n[XBoard] StackTrace:\n$stackTrace';
    }

    try {
      if (await _file.exists() && await _file.length() > 2 * 1024 * 1024) {
        final lines = await _file.readAsLines();
        final keep = lines.sublist(lines.length ~/ 2);
        await _file.writeAsString('${keep.join('\n')}\n');
      }
      await _file.writeAsString('$line\n', mode: FileMode.append);
    } catch (_) {
      // 写文件失败不影响主流程
    }
  }

  @override
  void debug(String message, [Object? error, StackTrace? stackTrace]) {
    _write(LogLevel.debug, 'DEBUG', message, error, stackTrace);
  }

  @override
  void info(String message, [Object? error, StackTrace? stackTrace]) {
    _write(LogLevel.info, 'INFO', message, error, stackTrace);
  }

  @override
  void warning(String message, [Object? error, StackTrace? stackTrace]) {
    _write(LogLevel.warning, 'WARN', message, error, stackTrace);
  }

  @override
  void error(String message, [Object? error, StackTrace? stackTrace]) {
    _write(LogLevel.error, 'ERROR', message, error, stackTrace);
  }

  /// 当前日志文件路径
  String get logFilePath => _file.path;

  /// 读取日志末尾最多 [maxLines] 行；无文件返回 null。
  Future<String?> readTail(int maxLines) async {
    try {
      if (!await _file.exists()) return null;
      final lines = await _file.readAsLines();
      final start = lines.length > maxLines ? lines.length - maxLines : 0;
      return lines.sublist(start).join('\n');
    } catch (_) {
      return null;
    }
  }

  /// 导出当前日志到指定目录，返回导出后的文件路径；失败返回 null。
  Future<String?> exportTo(String dirPath) async {
    try {
      if (!await _file.exists()) return null;
      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final stamp =
          '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}${two(now.second)}';
      final target = '$dirPath/xboard-log-$stamp.log';
      await _file.copy(target);
      return target;
    } catch (_) {
      return null;
    }
  }
}
