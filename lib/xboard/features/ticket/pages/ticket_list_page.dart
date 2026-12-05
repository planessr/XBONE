import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart';
import 'package:fl_clash/xboard/features/ticket/providers/ticket_provider.dart';
import 'package:fl_clash/xboard/features/ticket/utils/ticket_status.dart';

class TicketListPage extends ConsumerStatefulWidget {
  const TicketListPage({super.key});

  @override
  ConsumerState<TicketListPage> createState() => _TicketListPageState();
}

class _TicketListPageState extends ConsumerState<TicketListPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(ticketProvider.notifier).fetch();
    });
  }

  String _formatTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ticketProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final isDesktop = Platform.isLinux || Platform.isWindows || Platform.isMacOS;

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的工单'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '新建工单',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: () => context.push('/ticket/create'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(ticketProvider.notifier).fetch(),
        child: _buildBody(context, state, colorScheme, isDesktop),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/ticket/create'),
        icon: const Icon(Icons.add),
        label: const Text('新建工单'),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    TicketState state,
    ColorScheme colorScheme,
    bool isDesktop,
  ) {
    if (state.isLoading && state.tickets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null && state.tickets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                state.error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => ref.read(ticketProvider.notifier).fetch(),
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }

    if (state.tickets.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(
            child: Column(
              children: [
                Icon(Icons.inbox_outlined, size: 56, color: Colors.grey),
                SizedBox(height: 12),
                Text('还没有工单，点击右下角新建反馈问题'),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(isDesktop ? 20 : 12),
      itemCount: state.tickets.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final ticket = state.tickets[index];
        return _TicketCard(
          ticket: ticket,
          formatTime: _formatTime,
          onTap: () => context.push('/ticket/${ticket.id}'),
        );
      },
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({
    required this.ticket,
    required this.formatTime,
    required this.onTap,
  });

  final TicketModel ticket;
  final String Function(DateTime) formatTime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ticket.subject,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _Chip(
                    text: TicketStatus.statusText(ticket.status),
                    color: TicketStatus.statusColor(ticket.status, colorScheme),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (ticket.message != null && ticket.message!.isNotEmpty)
                Text(
                  ticket.message!,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _Chip(
                    text: TicketStatus.replyText(ticket.replyStatus),
                    color: TicketStatus.replyColor(ticket.replyStatus, colorScheme),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    text: '优先级 ${TicketStatus.levelText(ticket.level)}',
                    color: TicketStatus.levelColor(ticket.level, colorScheme),
                  ),
                  const Spacer(),
                  Text(
                    formatTime(ticket.updatedAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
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
      child: Text(
        text,
        style: TextStyle(fontSize: 12, color: color),
      ),
    );
  }
}
