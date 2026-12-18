/// XBONE 域名常量
/// - 后端 API 面板：gly.xbone.fyi
/// - 订阅拉取：subscriberaddress.xbone.fyi
/// - 展示给用户的域名：wk.xbone.fyi
class XboneDomains {
  static const apiHost = 'gly.xbone.fyi';
  static const subscriptionHost = 'subscriberaddress.xbone.fyi';
  static const displayHost = 'wk.xbone.fyi';

  /// 把服务端下发的订阅链接统一改写为订阅专用域名
  static String normalizeSubscriptionUrl(String url) {
    if (url.isEmpty) return url;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return url;
    if (uri.host == subscriptionHost) return url;
    try {
      return uri.replace(host: subscriptionHost).toString();
    } catch (_) {
      return url;
    }
  }
}
