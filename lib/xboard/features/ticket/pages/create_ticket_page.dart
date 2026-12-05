import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_clash/xboard/features/shared/shared.dart';
import 'package:fl_clash/xboard/features/ticket/providers/ticket_provider.dart';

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
      _showHint('请填写工单标题');
      return;
    }
    if (message.isEmpty) {
      _showHint('请填写问题描述');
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
          const SnackBar(content: Text('工单已提交')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) _showHint('提交失败：$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showHint(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('新建工单'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            XBInputField(
              controller: _subjectController,
              labelText: '标题',
              hintText: '一句话描述你的问题',
              prefixIcon: Icons.subject,
            ),
            const SizedBox(height: 16),
            Text(
              '优先级',
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            _LevelSelector(
              level: _level,
              onChanged: (v) => setState(() => _level = v),
            ),
            const SizedBox(height: 16),
            Text(
              '问题描述',
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _messageController,
              maxLines: 6,
              decoration: InputDecoration(
                hintText: '请尽量写明：遇到的现象、出现时间、相关账号或节点信息，方便客服快速处理。',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              label: Text(_submitting ? '提交中…' : '提交工单'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelSelector extends StatelessWidget {
  const _LevelSelector({required this.level, required this.onChanged});

  final int level;
  final ValueChanged<int> onChanged;

  static const _options = [
    {'value': 0, 'label': '低'},
    {'value': 1, 'label': '中'},
    {'value': 2, 'label': '高'},
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: _options.map((opt) {
        final value = opt['value'] as int;
        final selected = value == level;
        return Padding(
          padding: const EdgeInsets.only(right: 12),
          child: ChoiceChip(
            label: Text(opt['label'] as String),
            selected: selected,
            onSelected: (_) => onChanged(value),
          ),
        );
      }).toList(),
    );
  }
}
