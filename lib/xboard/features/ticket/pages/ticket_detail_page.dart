import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart';
import 'package:fl_clash/xboard/adapter/state/ticket_state.dart';
import 'package:fl_clash/xboard/features/ticket/providers/ticket_provider.dart';
import 'package:fl_clash/xboard/features/ticket/utils/ticket_status.dart';
import 'package:fl_clash/xboard/core/core.dart';

final _logger = FileLogger('ticket_detail_page.dart');

class TicketDetailPage extends ConsumerStatefulWidget {
  const TicketDetailPage({super.key, required this.ticketId});

  final int ticketId;

  @override
  ConsumerState<TicketDetailPage> createState() => _TicketDetailPageState();
}

class _TicketDetailPageState extends ConsumerState<TicketDetailPage> {
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _formatTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  Future<void> _sendReply() async {
    final message = _replyController.text.trim();
    if (message.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await ref.read(ticketProvider.notifier).reply(widget.ticketId, message);
      _replyController.clear();
      // 重新拉取详情，刷新对话记录
      ref.invalidate(getTicketProvider(widget.ticketId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('回复失败：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _closeTicket() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('关闭工单'),
        content: const Text('确定要关闭这个工单吗？关闭后将无法继续回复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('关闭', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref.read(ticketProvider.notifier).close(widget.ticketId);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('关闭失败：$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(getTicketProvider(widget.ticketId));
    final isDesktop =
        Platform.isLinux || Platform.isWindows || Platform.isMacOS;

    return Scaffold(
      appBar: AppBar(
        title: detailAsync.maybeWhen(
          data: (d) =>
              Text(d.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
          orElse: () => const Text('工单详情'),
        ),
        centerTitle: true,
        actions: [
          detailAsync.maybeWhen(
            data: (d) => d.status == 1
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: '关闭工单',
                    icon: const Icon(Icons.lock_outline),
                    onPressed: _closeTicket,
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text('加载失败：$e'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () =>
                    ref.invalidate(getTicketProvider(widget.ticketId)),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
        data: (detail) {
          _logger
              .info('[工单详情页] 渲染工单 ${detail.id}，消息数=${detail.messages.length}，'
                  'status=${detail.status} replyStatus=${detail.replyStatus}');
          for (var i = 0; i < detail.messages.length; i++) {
            final m = detail.messages[i];
            _logger.info('[工单详情页] 消息[$i] isMe=${m.isMe} '
                '内容="${m.message}" 时间=${m.createdAt.toIso8601String()}');
          }
          return Column(
            children: [
              _buildHeader(context, detail),
              Expanded(child: _buildMessages(detail)),
              if (detail.status != 1)
                _buildReplyBar(context)
              else
                _buildClosedHint(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, TicketDetailModel detail) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      child: Row(
        children: [
          _Chip(
            text: TicketStatus.statusText(detail.status),
            color: TicketStatus.statusColor(detail.status, colorScheme),
          ),
          const SizedBox(width: 8),
          _Chip(
            text: TicketStatus.replyText(detail.replyStatus),
            color: TicketStatus.replyColor(detail.replyStatus, colorScheme),
          ),
          const SizedBox(width: 8),
          _Chip(
            text: '优先级 ${TicketStatus.levelText(detail.level)}',
            color: TicketStatus.levelColor(detail.level, colorScheme),
          ),
          const Spacer(),
          Text(
            _formatTime(detail.createdAt),
            style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildMessages(TicketDetailModel detail) {
    if (detail.messages.isEmpty) {
      return const Center(child: Text('暂无对话记录'));
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(14),
      itemCount: detail.messages.length,
      itemBuilder: (context, index) {
        final msg = detail.messages[index];
        try {
          return _MessageBubble(
            message: msg,
            formatTime: _formatTime,
          );
        } catch (e, st) {
          _logger.error('[工单详情页] 构建消息[$index]失败', e, st);
          return const SizedBox.shrink();
        }
      },
    );
  }

  Widget _buildReplyBar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            offset: Offset(0, -1),
            blurRadius: 4,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _replyController,
              decoration: InputDecoration(
                hintText: '输入回复内容…',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
              ),
              maxLines: null,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendReply(),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: colorScheme.primary,
            child: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.send, color: Colors.white),
                    onPressed: _sendReply,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildClosedHint() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Text(
        '该工单已关闭，如需继续反馈请新建工单。',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.grey),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.formatTime});

  final TicketMessageModel message;
  final String Function(DateTime) formatTime;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isMe = message.isMe;
    final maxBubbleWidth = MediaQuery.of(context).size.width * 0.75;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isMe
                ? colorScheme.primary
                : colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment:
                isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                message.message,
                style: TextStyle(
                  color: isMe ? colorScheme.onPrimary : colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatTime(message.createdAt),
                style: TextStyle(
                  fontSize: 11,
                  color: isMe
                      ? colorScheme.onPrimary.withValues(alpha: 0.7)
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, color: color)),
    );
  }
}
