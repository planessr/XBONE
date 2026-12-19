import 'package:flutter/material.dart';
import 'package:fl_clash/xboard/ui/xb_l10n.dart';

class TunIntroductionDialog extends StatelessWidget {
  const TunIntroductionDialog({super.key});
  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false, // 防止点击外部关闭
      builder: (context) => const TunIntroductionDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      icon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.shield,
          color: Colors.green.shade600,
          size: 32,
        ),
      ),
      title: Text(
        context.xb('TUN 模式', 'TUN mode'),
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 20,
        ),
        textAlign: TextAlign.center,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.xb(
                'TUN 模式是一种高级网络代理技术，通过虚拟网络接口实现更完整的流量代理。',
                'TUN mode is an advanced proxy technique that captures traffic through a virtual network interface.',
              ),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.8),
                  ),
            ),
            const SizedBox(height: 16),
            _buildFeatureItem(
              context,
              Icons.network_check,
              context.xb('全流量代理', 'Full traffic proxying'),
              context.xb('捕获所有应用的网络流量，无需单独配置',
                  'Captures traffic from every app with no extra setup'),
            ),
            const SizedBox(height: 12),
            _buildFeatureItem(
              context,
              Icons.security,
              context.xb('透明代理', 'Transparent proxy'),
              context.xb('应用无感知的代理模式，兼容性更好',
                  'Apps need no awareness, better compatibility'),
            ),
            const SizedBox(height: 12),
            _buildFeatureItem(
              context,
              Icons.speed,
              context.xb('性能优化', 'Better performance'),
              context.xb('减少代理层级，提升网络访问速度',
                  'Fewer proxy layers, faster network access'),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline,
                        size: 20,
                        color: Colors.amber.shade700,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        context.xb('推荐使用方式', 'Recommended setup'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: Colors.amber.shade700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.xb('• 日常使用：规则 + TUN（智能分流，性能最佳）',
                        '• Daily use: Rule + TUN (smart routing, best performance)'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.8),
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.xb('• 备用方案：全局 + TUN（如规则模式异常时使用）',
                        '• Fallback: Global + TUN (if rules misbehave)'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.8),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            context.xb('稍后再说', 'Later'),
            style: TextStyle(
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.6),
            ),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.green.shade600,
            foregroundColor: Colors.white,
          ),
          child: Text(context.xb('开启 TUN', 'Enable TUN')),
        ),
      ],
    );
  }

  Widget _buildFeatureItem(
    BuildContext context,
    IconData icon,
    String title,
    String description,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 2),
          child: Icon(
            icon,
            size: 20,
            color: Colors.green.shade600,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              Text(
                description,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.7),
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
