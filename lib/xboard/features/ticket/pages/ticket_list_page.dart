import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart';

import 'package:fl_clash/xboard/features/ticket/providers/ticket_provider.dart';
import 'package:fl_clash/xboard/features/ticket/utils/ticket_status.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';

/// 我的工单（复刻 My tickets）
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
    final cs = Theme.of(context).colorScheme;

    return XbScaffold(
      child: Column(
        children: [
          XbHeader(
            title: context.xb('我的工单', 'My tickets'),
            trailing: GestureDetector(
              onTap: () => context.push('/ticket/create'),
              child: Container(
                width: 38,
                height: 38,
                decoration: XbDeco.icon(
                    XbColors.brandSoft, const Color(0xFF5B4BD6),
                    radius: 12),
                child: const Icon(Icons.add_comment_rounded,
                    size: 18, color: Colors.white),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: XbColors.brandSoft,
              backgroundColor: XbColors.card,
              onRefresh: () => ref.read(ticketProvider.notifier).fetch(),
              child: _buildBody(context, state, cs),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, TicketState state, ColorScheme cs) {
    if (state.isLoading && state.tickets.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: XbColors.brandSoft),
      );
    }

    if (state.error != null && state.tickets.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 90),
          const Icon(Icons.error_outline_rounded,
              size: 44, color: XbColors.danger),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              state.error!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: XbColors.textSub),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: SizedBox(
              width: 140,
              child: XbPrimaryButton(
                label: context.xb('重试', 'Retry'),
                height: 42,
                onTap: () => ref.read(ticketProvider.notifier).fetch(),
              ),
            ),
          ),
        ],
      );
    }

    if (state.tickets.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 110),
          const Icon(Icons.inbox_rounded, size: 52, color: XbColors.textDim),
          const SizedBox(height: 14),
          Center(
            child: Text(
              context.xb('还没有工单', 'No tickets yet'),
              style: const TextStyle(fontSize: 14, color: XbColors.textSub),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              context.xb('遇到问题可以提交工单，我们会人工跟进',
                  'Open a ticket and our team will follow up'),
              style: XbText.tiny,
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              width: 180,
              child: XbPrimaryButton(
                label: context.xb('新建工单', 'New ticket'),
                icon: Icons.add_rounded,
                height: 44,
                onTap: () => context.push('/ticket/create'),
              ),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: state.tickets.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final ticket = state.tickets[index];
        return _TicketCard(
          ticket: ticket,
          formatTime: _formatTime,
          statusText: TicketStatus.statusText(ticket.status),
          statusColor: TicketStatus.statusColor(ticket.status, cs),
          replyText: TicketStatus.replyText(ticket.replyStatus),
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
    required this.statusText,
    required this.statusColor,
    required this.replyText,
    required this.onTap,
  });

  final TicketModel ticket;
  final String Function(DateTime) formatTime;
  final String statusText;
  final Color statusColor;
  final String replyText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return XbCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  ticket.subject,
                  style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: XbColors.text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _pill(statusText, statusColor),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded,
                  size: 18, color: XbColors.textDim),
            ],
          ),
          if (ticket.message != null && ticket.message!.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              ticket.message!,
              style: const TextStyle(
                  fontSize: 12, height: 1.5, color: XbColors.textSub),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              _pill(replyText, XbColors.brandSoft),
              const Spacer(),
              Text(formatTime(ticket.updatedAt), style: XbText.tiny),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(text, style: TextStyle(fontSize: 10.5, color: color)),
    );
  }
}
