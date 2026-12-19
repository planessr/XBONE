import 'package:flutter/widgets.dart';

import 'xb_l10n.dart';

/// 节点名 → 地区国旗 / 地区名（节点卡、检测页共用）
class XbRegion {
  final String flag;
  final String label;

  const XbRegion(this.flag, this.label);

  /// 英文地区名（语言切换用）
  static const _enNames = <String, String>{
    '香港': 'Hong Kong',
    '台湾': 'Taiwan',
    '日本': 'Japan',
    '新加坡': 'Singapore',
    '美国': 'United States',
    '韩国': 'South Korea',
    '德国': 'Germany',
    '英国': 'United Kingdom',
    '法国': 'France',
    '荷兰': 'Netherlands',
    '加拿大': 'Canada',
    '澳大利亚': 'Australia',
    '印度': 'India',
    '土耳其': 'Turkey',
    '俄罗斯': 'Russia',
    '马来西亚': 'Malaysia',
    '泰国': 'Thailand',
    '越南': 'Vietnam',
    '菲律宾': 'Philippines',
    '印尼': 'Indonesia',
    '巴西': 'Brazil',
    '南非': 'South Africa',
    '阿联酋': 'UAE',
    '瑞士': 'Switzerland',
    '瑞典': 'Sweden',
    '波兰': 'Poland',
    '西班牙': 'Spain',
    '意大利': 'Italy',
    '中国': 'China',
    '阿根廷': 'Argentina',
    '奥地利': 'Austria',
    '爱尔兰': 'Ireland',
    '芬兰': 'Finland',
    '挪威': 'Norway',
    '丹麦': 'Denmark',
    '乌克兰': 'Ukraine',
    '以色列': 'Israel',
  };

  String labelIn(BuildContext context) =>
      context.xb(label, _enNames[label] ?? label);

  static const _hk = XbRegion('🇭🇰', '香港');
  static const _tw = XbRegion('🇹🇼', '台湾');
  static const _jp = XbRegion('🇯🇵', '日本');
  static const _sg = XbRegion('🇸🇬', '新加坡');
  static const _us = XbRegion('🇺🇸', '美国');
  static const _kr = XbRegion('🇰🇷', '韩国');
  static const _de = XbRegion('🇩🇪', '德国');
  static const _gb = XbRegion('🇬🇧', '英国');
  static const _fr = XbRegion('🇫🇷', '法国');
  static const _nl = XbRegion('🇳🇱', '荷兰');
  static const _ca = XbRegion('🇨🇦', '加拿大');
  static const _au = XbRegion('🇦🇺', '澳大利亚');
  static const _in = XbRegion('🇮🇳', '印度');
  static const _tr = XbRegion('🇹🇷', '土耳其');
  static const _ru = XbRegion('🇷🇺', '俄罗斯');
  static const _my = XbRegion('🇲🇾', '马来西亚');
  static const _th = XbRegion('🇹🇭', '泰国');
  static const _vn = XbRegion('🇻🇳', '越南');
  static const _ph = XbRegion('🇵🇭', '菲律宾');
  static const _id = XbRegion('🇮🇩', '印尼');
  static const _br = XbRegion('🇧🇷', '巴西');
  static const _za = XbRegion('🇿🇦', '南非');
  static const _ae = XbRegion('🇦🇪', '阿联酋');
  static const _ch = XbRegion('🇨🇭', '瑞士');
  static const _se = XbRegion('🇸🇪', '瑞典');
  static const _pl = XbRegion('🇵🇱', '波兰');
  static const _es = XbRegion('🇪🇸', '西班牙');
  static const _it = XbRegion('🇮🇹', '意大利');
  static const _cn = XbRegion('🇨🇳', '中国');
  static const unknown = XbRegion('🌐', '');

  static const table = <String, XbRegion>{
    '香港': _hk,
    '台湾': _tw,
    '日本': _jp,
    '新加坡': _sg,
    '美国': _us,
    '韩国': _kr,
    '德国': _de,
    '英国': _gb,
    '法国': _fr,
    '荷兰': _nl,
    '加拿大': _ca,
    '澳大利亚': _au,
    '印度': _in,
    '土耳其': _tr,
    '俄罗斯': _ru,
    '马来西亚': _my,
    '泰国': _th,
    '越南': _vn,
    '菲律宾': _ph,
    '印尼': _id,
    '巴西': _br,
    '阿根廷': XbRegion('🇦🇷', '阿根廷'),
    '南非': _za,
    '阿联酋': _ae,
    '瑞士': _ch,
    '瑞典': _se,
    '波兰': _pl,
    '西班牙': _es,
    '意大利': _it,
    '奥地利': XbRegion('🇦🇹', '奥地利'),
    '爱尔兰': XbRegion('🇮🇪', '爱尔兰'),
    '芬兰': XbRegion('🇫🇮', '芬兰'),
    '挪威': XbRegion('🇳🇴', '挪威'),
    '丹麦': XbRegion('🇩🇰', '丹麦'),
    '乌克兰': XbRegion('🇺🇦', '乌克兰'),
    '以色列': XbRegion('🇮🇱', '以色列'),
    '中国': _cn,
  };

  static const _keywords = <String, XbRegion>{
    'HONG KONG': _hk,
    'HONGKONG': _hk,
    'HK': _hk,
    'TAIWAN': _tw,
    'TW': _tw,
    'JAPAN': _jp,
    'TOKYO': _jp,
    'JP': _jp,
    'SINGAPORE': _sg,
    'SG': _sg,
    'UNITED STATES': _us,
    'USA': _us,
    'US': _us,
    'KOREA': _kr,
    'KR': _kr,
    'GERMANY': _de,
    'DE': _de,
    'LONDON': _gb,
    'UK': _gb,
    'GB': _gb,
    'FRANCE': _fr,
    'FR': _fr,
    'NETHERLANDS': _nl,
    'NL': _nl,
    'CANADA': _ca,
    'CA': _ca,
    'AUSTRALIA': _au,
    'AU': _au,
    'INDIA': _in,
    'IN': _in,
    'TURKEY': _tr,
    'TR': _tr,
    'RUSSIA': _ru,
    'RU': _ru,
    'MALAYSIA': _my,
    'MY': _my,
    'THAILAND': _th,
    'TH': _th,
    'VIETNAM': _vn,
    'VN': _vn,
    'PHILIPPINES': _ph,
    'PH': _ph,
    'INDONESIA': _id,
    'ID': _id,
    'BRAZIL': _br,
    'BR': _br,
    'SOUTH AFRICA': _za,
    'ZA': _za,
    'DUBAI': _ae,
    'AE': _ae,
    'SWITZERLAND': _ch,
    'CH': _ch,
    'SWEDEN': _se,
    'SE': _se,
    'POLAND': _pl,
    'PL': _pl,
    'SPAIN': _es,
    'ES': _es,
    'ITALY': _it,
    'IT': _it,
  };

  static XbRegion of(String name) {
    for (final entry in table.entries) {
      if (name.contains(entry.key)) return entry.value;
    }
    final upper = name.toUpperCase();
    for (final entry in _keywords.entries) {
      if (upper.contains(entry.key)) return entry.value;
    }
    return unknown;
  }
}
