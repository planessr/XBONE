import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/material.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

class Window {
  init(int version) async {
    final props = globalState.config.windowProps;
    final acquire = await singleInstanceLock.acquire();
    if (!acquire) {
      exit(0);
    }
    if (Platform.isWindows) {
      protocol.register("clash");
      protocol.register("clashmeta");
      protocol.register("flclash");
    }
    await windowManager.ensureInitialized();

    // 获取主屏幕信息
    final primaryDisplay = await screenRetriever.getPrimaryDisplay();
    final screenSize = primaryDisplay.size;

    // 计算合适的窗口尺寸
    // 1. 如果配置的尺寸小于屏幕的 92%，使用配置的尺寸
    // 2. 如果配置的尺寸过大，则限制在屏幕的 92%（留出任务栏和边距）
    final maxWidth = screenSize.width * 0.92;
    final maxHeight = screenSize.height * 0.92;

    // 桌面端统一按手机窗口比例启动（约 430×900），保证 UI 与手机端一致且完整显示；
    // 屏幕太小时按可用区域的 92% 收敛，避免窗口超出屏幕。
    const phoneWidth = 430.0;
    const phoneHeight = 900.0;
    final windowWidth = phoneWidth > maxWidth ? maxWidth : phoneWidth;
    final windowHeight = phoneHeight > maxHeight ? maxHeight : phoneHeight;

    // 最小窗口尺寸：保证界面不会被压得太小；不设置最大尺寸，允许最大化和自由拉大
    const minWindowSize = Size(380, 560);

    WindowOptions windowOptions = WindowOptions(
      size: Size(windowWidth, windowHeight),
      minimumSize: minWindowSize,
    );
    // Linux 保留系统标题栏，保证窗口可拖动/关闭；Windows 与新版 macOS 用自绘标题栏
    if (!Platform.isLinux && (!Platform.isMacOS || version > 10)) {
      await windowManager.setTitleBarStyle(TitleBarStyle.hidden);
    }
    if (!Platform.isMacOS) {
      final left = props.left ?? 0;
      final top = props.top ?? 0;
      final right = left + props.width;
      final bottom = top + props.height;
      if (left == 0 && top == 0) {
        await windowManager.setAlignment(Alignment.center);
      } else {
        final displays = await screenRetriever.getAllDisplays();
        final isPositionValid = displays.any(
          (display) {
            final displayBounds = Rect.fromLTWH(
              display.visiblePosition!.dx,
              display.visiblePosition!.dy,
              display.size.width,
              display.size.height,
            );
            return displayBounds.contains(Offset(left, top)) ||
                displayBounds.contains(Offset(right, bottom));
          },
        );
        if (isPositionValid) {
          await windowManager.setPosition(
            Offset(
              left,
              top,
            ),
          );
        }
      }
    }
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.setPreventClose(true);
      await windowManager.setResizable(true); // 允许自由缩放与最大化
    });
  }

  show() async {
    render?.resume();
    await windowManager.show();
    await windowManager.focus();
    await windowManager.setSkipTaskbar(false);
  }

  Future<bool> get isVisible async {
    final value = await windowManager.isVisible();
    commonPrint.log("window visible check: $value");
    return value;
  }

  close() async {
    exit(0);
  }

  hide() async {
    render?.pause();
    await windowManager.hide();
    await windowManager.setSkipTaskbar(true);
  }
}

final window = system.isDesktop ? Window() : null;
