import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fl_clash/xboard/features/ticket/providers/ticket_provider.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

class CreateTicketPage extends ConsumerStatefulWidget {
  const CreateTicketPage({super.key});

  @override
  ConsumerState<CreateTicketPage> createState() => _CreateTicketPageState();
}

class _CreateTicketPageState extends ConsumerState<CreateTicketPage> {
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  int _level = 1; // 0=低, 1=中, 2=高
  bool _submitting = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final subject = _subjectController.text.trim();
    final message = _messageController.text.trim();

    if (subject.isEmpty) {
      _showHint(context.xb('请填写工单标题', 'Please enter a subject'));
      return;
    }
    if (message.isEmpty) {
      _showHint(context.xb('请填写问题描述', 'Please describe the issue'));
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(ticketProvider.notifier).create(
            subject: subject,
            message: message,
            level: _level,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: XbColors.cardSoft,
            content: Text(context.xb('工单已提交', 'Ticket submitted')),
          ),
        );
        context.pop();
      }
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
          XbHeader(title: context.xb('新建工单', 'New ticket')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                XbSectionTitle(context.xb('标题', 'Subject')),
                XbField(
                  controller: _subjectController,
                  hint:
                      context.xb('一句话描述你的问题', 'One line summary of the issue'),
                ),
                XbSectionTitle(context.xb('优先级', 'Priority')),
                Wrap(
                  spacing: 9,
                  children: [
                    XbChip(
                      label: context.xb('低', 'Low'),
                      selected: _level == 0,
                      onTap: () => setState(() => _level = 0),
                    ),
                    XbChip(
                      label: context.xb('中', 'Normal'),
                      selected: _level == 1,
                      onTap: () => setState(() => _level = 1),
                    ),
                    XbChip(
                      label: context.xb('高', 'High'),
                      selected: _level == 2,
                      onTap: () => setState(() => _level = 2),
                    ),
                  ],
                ),
                XbSectionTitle(context.xb('问题描述', 'Description')),
                XbField(
                  controller: _messageController,
                  hint: context.xb(
                    '请写明：遇到的现象、出现时间、相关账号或节点信息，方便客服快速处理。',
                    'Describe what happened, when, and which node or account is involved.',
                  ),
                  minLines: 6,
                  maxLines: 10,
                ),
                const SizedBox(height: 22),
                XbPrimaryButton(
                  label: _submitting
                      ? context.xb('提交中…', 'Submitting…')
                      : context.xb('提交工单', 'Submit ticket'),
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
