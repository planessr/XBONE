/// 节点名 → 地区旗帜 + 地区名
///
/// 订阅里的节点命名五花八门（`Aly-HK-02`、`香港 01`、`🇭🇰 HK-03`、`HongKong-1`…），
/// 这里用一组关键词把名字归到一个地区，首页服务器卡用它显示旗帜和地区。
class XbRegion {
  final String emoji;
  final String label;

  const XbRegion(this.emoji, this.label);

  static const hk = XbRegion('🇭🇰', '香港');
  static const tw = XbRegion('🇹🇼', '台湾');
  static const jp = XbRegion('🇯🇵', '日本');
  static const sg = XbRegion('🇸🇬', '新加坡');
  static const kr = XbRegion('🇰🇷', '韩国');
  static const us = XbRegion('🇺🇸', '美国');
  static const gb = XbRegion('🇬🇧', '英国');
  static const de = XbRegion('🇩🇪', '德国');
  static const fr = XbRegion('🇫🇷', '法国');
  static const nl = XbRegion('🇳🇱', '荷兰');
  static const ca = XbRegion('🇨🇦', '加拿大');
  static const au = XbRegion('🇦🇺', '澳大利亚');
  static const my = XbRegion('🇲🇾', '马来西亚');
  static const th = XbRegion('🇹🇭', '泰国');
  static const vn = XbRegion('🇻🇳', '越南');
  static const ph = XbRegion('🇵🇭', '菲律宾');
  static const id = XbRegion('🇮🇩', '印尼');
  static const in_ = XbRegion('🇮🇳', '印度');
  static const tr = XbRegion('🇹🇷', '土耳其');
  static const ru = XbRegion('🇷🇺', '俄罗斯');
  static const ae = XbRegion('🇦🇪', '阿联酋');
  static const br = XbRegion('🇧🇷', '巴西');
  static const ch = XbRegion('🇨🇭', '瑞士');
  static const it = XbRegion('🇮🇹', '意大利');
  static const es = XbRegion('🇪🇸', '西班牙');
  static const se = XbRegion('🇸🇪', '瑞典');
  static const pl = XbRegion('🇵🇱', '波兰');
  static const mo = XbRegion('🇲🇴', '澳门');
  static const cn = XbRegion('🇨🇳', '中国');

  /// 关键词表：顺序即优先级，地区代码用「两侧不是字母」去匹配，避免 us 命中 russia
  static const List<(String, XbRegion)> _table = [
    ('香港', hk), ('hong kong', hk), ('hongkong', hk), ('hkg', hk),
    ('台湾', tw), ('台灣', tw), ('taiwan', tw), ('tpe', tw),
    ('日本', jp), ('东京', jp), ('大阪', jp), ('japan', jp), ('tokyo', jp), ('osaka', jp),
    ('新加坡', sg), ('狮城', sg), ('singapore', sg), ('sgp', sg),
    ('韩国', kr), ('韓國', kr), ('首尔', kr), ('korea', kr), ('seoul', kr),
    ('美国', us), ('美國', us), ('洛杉矶', us), ('圣何塞', us), ('西雅图', us),
    ('united states', us), ('los angeles', us), ('san jose', us), ('seattle', us),
    ('dallas', us), ('silicon valley', us),
    ('英国', gb), ('伦敦', gb), ('united kingdom', gb), ('london', gb),
    ('德国', de), ('法兰克福', de), ('germany', de), ('frankfurt', de),
    ('法国', fr), ('巴黎', fr), ('france', fr), ('paris', fr),
    ('荷兰', nl), ('阿姆斯特丹', nl), ('netherlands', nl), ('amsterdam', nl),
    ('加拿大', ca), ('canada', ca), ('toronto', ca),
    ('澳大利亚', au), ('澳洲', au), ('australia', au), ('sydney', au),
    ('马来西亚', my), ('吉隆坡', my), ('malaysia', my),
    ('泰国', th), ('thailand', th), ('bangkok', th),
    ('越南', vn), ('vietnam', vn),
    ('菲律宾', ph), ('philippines', ph),
    ('印尼', id), ('印度尼西亚', id), ('indonesia', id), ('jakarta', id),
    ('印度', in_), ('india', in_), ('mumbai', in_),
    ('土耳其', tr), ('turkey', tr), ('istanbul', tr),
    ('俄罗斯', ru), ('russia', ru), ('moscow', ru),
    ('阿联酋', ae), ('迪拜', ae), ('emirates', ae), ('dubai', ae),
    ('巴西', br), ('brazil', br), ('sao paulo', br),
    ('瑞士', ch), ('switzerland', ch), ('zurich', ch),
    ('意大利', it), ('italy', it), ('milan', it),
    ('西班牙', es), ('spain', es), ('madrid', es),
    ('瑞典', se), ('sweden', se), ('stockholm', se),
    ('波兰', pl), ('poland', pl), ('warsaw', pl),
    ('澳门', mo), ('澳門', mo), ('macau', mo), ('macao', mo),
    ('中国', cn), ('上海', cn), ('北京', cn), ('广州', cn), ('深圳', cn),
  ];

  /// 两字母地区代码（只在名字里以独立片段出现时才认）
  static const Map<String, XbRegion> _codes = {
    'hk': hk, 'hkg': hk, 'tw': tw, 'tpe': tw,
    'jp': jp, 'jpn': jp, 'nrt': jp, 'kix': jp,
    'sg': sg, 'sgp': sg, 'kr': kr, 'kor': kr, 'icn': kr,
    'us': us, 'usa': us, 'lax': us, 'sjc': us, 'sea': us, 'dfw': us,
    'uk': gb, 'gb': gb, 'lhr': gb,
    'de': de, 'fra': de, 'fr': fr, 'cdg': fr,
    'nl': nl, 'ams': nl, 'ca': ca, 'yyz': ca,
    'au': au, 'syd': au, 'my': my, 'kual': my,
    'th': th, 'bkk': th, 'vn': vn, 'ph': ph, 'mnl': ph,
    'id': id, 'cgk': id, 'in': in_, 'bom': in_,
    'tr': tr, 'ist': tr, 'ru': ru, 'svo': ru,
    'ae': ae, 'dxb': ae, 'br': br, 'ch': ch, 'zrh': ch,
    'it': it, 'es': es, 'se': se, 'pl': pl,
    'mo': mo, 'mac': mo, 'cn': cn,
  };

  /// 从节点名里认出地区；认不出返回 null
  static XbRegion? of(String? text) {
    final raw = (text ?? '').trim();
    if (raw.isEmpty) return null;

    // 1) 名字里直接带国旗 emoji 的，直接用
    for (final entry in _flagToRegion.entries) {
      if (raw.contains(entry.key)) return entry.value;
    }

    final lower = raw.toLowerCase();

    // 2) 中文/英文关键词
    for (final item in _table) {
      if (lower.contains(item.$1)) return item.$2;
    }

    // 3) 独立出现的两/三字母代码
    for (final part in lower.split(RegExp(r'[^a-z]+'))) {
      final hit = _codes[part];
      if (hit != null) return hit;
    }
    return null;
  }

  static const Map<String, XbRegion> _flagToRegion = {
    '🇭🇰': hk, '🇹🇼': tw, '🇯🇵': jp, '🇸🇬': sg, '🇰🇷': kr,
    '🇺🇸': us, '🇬🇧': gb, '🇩🇪': de, '🇫🇷': fr, '🇳🇱': nl,
    '🇨🇦': ca, '🇦🇺': au, '🇲🇾': my, '🇹🇭': th, '🇻🇳': vn,
    '🇵🇭': ph, '🇮🇩': id, '🇮🇳': in_, '🇹🇷': tr, '🇷🇺': ru,
    '🇦🇪': ae, '🇧🇷': br, '🇨🇭': ch, '🇮🇹': it, '🇪🇸': es,
    '🇸🇪': se, '🇵🇱': pl, '🇲🇴': mo, '🇨🇳': cn,
  };

  /// 去掉名字里的国旗 emoji 和常见前缀，方便在卡片上展示
  static String cleanName(String name) {
    var out = name;
    for (final flag in _flagToRegion.keys) {
      out = out.replaceAll(flag, '');
    }
    return out.trim();
  }
}
