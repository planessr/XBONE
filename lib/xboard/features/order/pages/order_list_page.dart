import 'package:flutter/material.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_xboard_sdk/flutter_xboard_sdk.dart';
import 'package:fl_clash/xboard/adapter/state/order_state.dart';
import 'package:fl_clash/xboard/features/payment/payment.dart';
import 'package:fl_clash/xboard/features/payment/widgets/payment_method_selector_dialog.dart';
import 'package:fl_clash/xboard/domain/domain.dart';

/// 订单记录列表页
class OrderListPage extends ConsumerWidget {
  const OrderListPage({super.key});

  // 状态码: 0=待付款, 1=开通中, 2=已取消, 3=已完成, 4=已折抵
  static String _statusText(BuildContext context, int status) {
    switch (status) {
      case 0:
        return context.xb('待支付', 'Unpaid');
      case 1:
        return context.xb('开通中', 'Processing');
      case 2:
        return context.xb('已取消', 'Cancelled');
      case 3:
        return context.xb('已完成', 'Completed');
      case 4:
        return context.xb('已折抵', 'Credited');
      default:
        return context.xb('未知', 'Unknown');
    }
  }

  static const Map<int, Color> _statusColor = {
    0: Colors.orange,
    1: Colors.blue,
    2: Colors.grey,
    3: Colors.green,
    4: Colors.purple,
  };

  String _formatTime(DateTime? t) {
    if (t == null) return '-';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(getOrdersProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.xb('我的订单', 'My orders')),
        centerTitle: true,
      ),
      body: ordersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 40, color: Colors.grey),
                const SizedBox(height: 12),
                Text('${context.xb('订单加载失败', 'Failed to load orders')}: $e',
                    textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
        data: (orders) {
          if (orders.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.receipt_long, size: 48, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(context.xb('暂无订单记录', 'No orders yet')),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) =>
                _buildOrderCard(context, ref, orders[index]),
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(
      BuildContext context, WidgetRef ref, OrderModel order) {
    final status = order.status ?? 0;
    final label = _statusText(context, status);
    final color = _statusColor[status] ?? Colors.grey;
    final planName = order.orderPlan?.name ??
        '${context.xb('套餐', 'Plan')} #${order.planId ?? '-'}';
    final amount = (order.totalAmount ?? 0).toStringAsFixed(2);
    final isPending = status == 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    planName,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child:
                      Text(label, style: TextStyle(color: color, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _InfoRow(
                label: context.xb('订单号', 'Order no.'),
                value: order.tradeNo ?? '-'),
            _InfoRow(
                label: context.xb('下单时间', 'Created'),
                value: _formatTime(order.createdAt)),
            _InfoRow(label: context.xb('金额', 'Amount'), value: '¥$amount'),
            if (isPending) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () =>
                      _continuePay(context, ref, order.tradeNo ?? ''),
                  child: Text(context.xb('继续支付', 'Pay now')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _continuePay(
      BuildContext context, WidgetRef ref, String tradeNo) async {
    if (tradeNo.isEmpty) return;
    final methods = ref.read(xboardAvailablePaymentMethodsProvider);
    if (methods.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(context.xb('暂无可支付方式', 'No payment method available'))));
      }
      return;
    }

    DomainPaymentMethod? method;
    if (methods.length == 1) {
      method = methods.first;
    } else {
      method = await PaymentMethodSelectorDialog.show(context,
          paymentMethods: methods);
    }
    if (method == null || !context.mounted) return;

    final notifier = ref.read(xboardPaymentProvider.notifier);
    final result = await notifier.submitPayment(
        tradeNo: tradeNo, method: method.id.toString());
    if (!context.mounted) return;

    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              context.xb('支付提交失败，请稍后重试', 'Payment failed, try again later'))));
      return;
    }

    final paymentType = result['type'] as int? ?? 0;
    final paymentData = result['data'];

    if (paymentType == -1) {
      // 余额/免费订单支付成功
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.xb('支付成功', 'Payment successful'))));
      return;
    }

    if (paymentData is String && paymentData.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: paymentData));
      final uri = Uri.parse(paymentData);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(context.xb('支付链接已复制，请在浏览器打开',
                'Payment link copied, open it in a browser'))));
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.xb('未获取到支付链接', 'No payment link returned'))));
    }
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(label,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13)),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
