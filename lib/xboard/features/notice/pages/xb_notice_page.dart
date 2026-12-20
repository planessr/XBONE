import 'package:fl_clash/xboard/domain/models/notice.dart';
import 'package:fl_clash/xboard/features/shared/widgets/xb_html_content.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:fl_clash/xboard/features/notice/providers/notice_provider.dart';
import 'package:fl_clash/xboard/ui/xb_theme.dart';
import 'package:fl_clash/xboard/ui/xb_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 通知页（首页右上角铃铛入口）
class XbNoticePage extends ConsumerStatefulWidget {
  const XbNoticePage({super.key});

  @override
  ConsumerState<XbNoticePage> createState() => _XbNoticePageState();
}

class _XbNoticePageState extends ConsumerState<XbNoticePage> {
  bool _timedOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(noticeProvider.notifier).fetchNotices();
    });
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _timedOut = true);
    });
  }

  String _fmtTime(DateTime t, BuildContext context) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 60) {
      return '${d.inMinutes <= 0 ? 1 : d.inMinutes} ${context.xb('分钟前', 'min ago')}';
    }
    if (d.inHours < 24) {
      return '${d.inHours} ${context.xb('小时前', 'h ago')}';
    }
    if (d.inDays < 30) {
      return '${d.inDays} ${context.xb('天前', 'd ago')}';
    }
    return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(xbThemeTickProvider); // 换肤即时刷新
    final state = ref.watch(noticeProvider);
    final notices = state.notices.where((e) => e.isVisible).toList();

    return Scaffold(
      backgroundColor: XbColors.bg,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [XbColors.bgTop, XbColors.bg],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 18, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back_ios_new_rounded,
                          size: 18, color: XbColors.text),
                    ),
                    Text(context.xb('通知', 'Notifications'), style: XbText.h1),
                  ],
                ),
              ),
              Expanded(
                child: state.isLoading && notices.isEmpty && !_timedOut
                    ? Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: XbColors.brand),
                        ),
                      )
                    : notices.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: XbDeco.icon(
                                      const Color(0xFFFFB020),
                                      const Color(0xFFF97316)),
                                  child: const Icon(
                                      Icons.notifications_off_rounded,
                                      size: 30,
                                      color: Colors.white),
                                ),
                                const SizedBox(height: 16),
                                Text(context.xb('暂无通知', 'No notifications'),
                                    style: XbText.body),
                                const SizedBox(height: 6),
                                Text(
                                    context.xb('有新的公告会出现在这里',
                                        'New announcements show up here'),
                                    style: XbText.tiny),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: notices.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) =>
                                _buildNotice(notices[index]),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotice(DomainNotice n) {
    return XbCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: XbDeco.icon(
                    const Color(0xFFFFB020), const Color(0xFFF97316),
                    radius: 10),
                child: const Icon(Icons.campaign_rounded,
                    size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  n.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: XbColors.text),
                ),
              ),
              const SizedBox(width: 8),
              Text(_fmtTime(n.createdAt, context), style: XbText.tiny),
            ],
          ),
          const SizedBox(height: 10),
          XbHtmlContent(
            content: n.content,
            textStyle:
                TextStyle(fontSize: 12.5, height: 1.6, color: XbColors.textSub),
          ),
          if (n.tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: n.tags
                  .map((t) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: XbColors.brand.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(t,
                            style: const TextStyle(
                                fontSize: 10, color: Color(0xFF9FA8FF))),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
