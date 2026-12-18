import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fl_clash/xboard/features/ticket/providers/ticket_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 反馈问题页（复刻 Report an App Issue）：设备、问题类型、描述 → 提交为工单
class XbFeedbackPage extends ConsumerStatefulWidget {
  const XbFeedbackPage({super.key});

  @override
  ConsumerState<XbFeedbackPage> createState() => _XbFeedbackPageState();
}

class _XbFeedbackPageState extends ConsumerState<XbFeedbackPage> {
  final _descController = TextEditingController();
  late String _device;
  String _type = 'appError';
  bool _submitting = false;

  static const _devices = [
    ('ios', 'iOS'),
    ('android', 'Android'),
    ('mac', 'Mac'),
    ('windows', 'Windows'),
    ('linux', 'Linux'),
  ];

  static const _types = [
    ('appError', '应用报错', 'App error'),
    ('wontStart', '无法启动', "Won't start"),
    ('crash', '崩溃或卡顿', 'Crash or lag'),
    ('display', '界面显示异常', 'Display issue'),
    ('suggestion', '功能建议', 'Suggestion'),
    ('other', '其他', 'Other'),
  ];

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      _device = 'android';
    } else if (Platform.isIOS) {
      _device = 'ios';
    } else if (Platform.isMacOS) {
      _device = 'mac';
    } else if (Platform.isWindows) {
      _device = 'windows';
    } else {
      _device = 'linux';
    }
  }

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final desc = _descController.text.trim();
    if (desc.isEmpty) {
      _showHint(context.xb('请描述遇到的问题', 'Please describe the issue'));
      return;
    }
    final typeZh = _types.firstWhere((e) => e.$1 == _type).$2;
    final deviceLabel = _devices
        .firstWhere((e) => e.$1 == _device, orElse: () => ('linux', 'Linux'))
        .$2;
    setState(() => _submitting = true);
    try {
      await ref.read(ticketProvider.notifier).create(
            subject: '[XBONE 反馈] $typeZh',
            message: '设备：$deviceLabel\n类型：$typeZh\n\n$desc',
            level: 1,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: XbColors.cardSoft,
          content: Text(context.xb(
              '反馈已提交，我们在工单里回复你', 'Feedback sent, we reply in your ticket')),
        ),
      );
      context.pop();
    } catch (e) {
      if (mounted) _showHint(context.xb('提交失败：$e', 'Failed: $e'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showHint(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: XbColors.cardSoft, content: Text(text)),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    return XbScaffold(
      child: Column(
        children: [
          XbHeader(title: context.xb('反馈问题', 'Report an App Issue')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0x1ADC9011),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: XbColors.warn.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline_rounded,
                          size: 17, color: XbColors.warn),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          context.xb(
                            '本页只处理客户端问题。服务器、速度、数据、套餐、续费或账号相关问题，请直接联系服务商。不确定是哪边的问题时，先跑一次网络诊断。',
                            'This page is for app issues only. Server, speed, data, plan or account issues are handled by your provider. Not sure which side it is? Run a network diagnostics first.',
                          ),
                          style: const TextStyle(
                              fontSize: 12,
                              height: 1.55,
                              color: Color(0xFFC9B8A8)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => context.push('/traffic'),
                      child: Row(
                        children: [
                          Icon(Icons.wifi_tethering_rounded,
                              size: 15, color: XbColors.brandSoft),
                          const SizedBox(width: 5),
                          Text(context.xb('网络诊断', 'Network Diagnostics'),
                              style: TextStyle(
                                  fontSize: 12, color: XbColors.brandSoft)),
                        ],
                      ),
                    ),
                  ],
                ),
                XbSectionTitle(context.xb('受影响设备', 'Affected device')),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in _devices)
                      XbChip(
                        label: d.$2,
                        selected: _device == d.$1,
                        onTap: () => setState(() => _device = d.$1),
                      ),
                  ],
                ),
                XbSectionTitle(context.xb('问题类型', 'Issue type')),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in _types)
                      XbChip(
                        label: context.xb(t.$2, t.$3),
                        selected: _type == t.$1,
                        onTap: () => setState(() => _type = t.$1),
                      ),
                  ],
                ),
                XbSectionTitle(context.xb('问题描述', 'Description')),
                XbField(
                  controller: _descController,
                  hint: context.xb(
                    '描述问题、发生时间以及如何复现。信息越详细，修复越快。',
                    'Describe the issue, when it happened, and how to reproduce it. More detail helps us fix it faster.',
                  ),
                  minLines: 6,
                  maxLines: 10,
                  maxLength: 2000,
                ),
                const SizedBox(height: 18),
                XbPrimaryButton(
                  label: _submitting
                      ? context.xb('提交中…', 'Submitting…')
                      : context.xb('提交反馈', 'Submit feedback'),
                  icon: Icons.send_rounded,
                  onTap: _submitting ? null : _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
