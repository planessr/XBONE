const $ = (id) => document.getElementById(id);
const TOKEN_KEY = 'xbone_token';
const PANEL_KEY = 'xbone_panel_token';
const state = { walletBalance: 0, plans: [], availableCommission: 0, couponCode: '', supportURL: '', proxies: [], nodes: {}, activeGroup: '', coreRunning: false, coreAlive: false, localSub: false };

// 切换账号 / 退出时清空内存态，避免上一账号的节点、余额、套餐、列表残留到新账号界面。
function resetState() {
  state.walletBalance = 0;
  state.plans = [];
  state.availableCommission = 0;
  state.couponCode = '';
  state.proxies = [];
  state.nodes = {};
  state.activeGroup = '';
  state.coreRunning = false;
  state.coreAlive = false;
  for (const k in pagerData) delete pagerData[k];
  for (const k in pagerState) delete pagerState[k];
}

function token() { return localStorage.getItem(TOKEN_KEY) || ''; }
function panelToken() { return localStorage.getItem(PANEL_KEY) || ''; }

// ---- 通用分页器 ----
const PAGE_SIZE = 8;
const pagerState = {};
const pagerData = {};

function drawPaged(containerId) {
  const d = pagerData[containerId];
  if (!d) return;
  const container = $(containerId);
  const pager = $(containerId + 'Pager');
  const items = d.items;
  if (!items.length) { container.innerHTML = ''; if (pager) pager.innerHTML = ''; return; }
  const pages = Math.max(1, Math.ceil(items.length / PAGE_SIZE));
  const st = pagerState[containerId] || (pagerState[containerId] = { page: 1 });
  if (st.page > pages) st.page = pages;
  const start = (st.page - 1) * PAGE_SIZE;
  container.innerHTML = items.slice(start, start + PAGE_SIZE).map(d.renderItem).join('');

  if (!pager) return;
  if (pages <= 1) { pager.innerHTML = ''; return; }
  let nums = '';
  for (let i = 1; i <= pages; i++) {
    nums += `<button class="pager-page ${i === st.page ? 'active' : ''}" data-page="${i}">${i}</button>`;
  }
  pager.innerHTML = `
    <button data-nav="prev" ${st.page === 1 ? 'disabled' : ''}>上一页</button>
    ${nums}
    <button data-nav="next" ${st.page === pages ? 'disabled' : ''}>下一页</button>
    <span class="pager-info">第 ${st.page}/${pages} 页 · 共 ${items.length} 条</span>`;
  pager.querySelectorAll('[data-page]').forEach(b => {
    b.onclick = () => { st.page = Number(b.dataset.page); drawPaged(containerId); };
  });
  const prev = pager.querySelector('[data-nav="prev"]');
  const next = pager.querySelector('[data-nav="next"]');
  if (prev) prev.onclick = () => { if (st.page > 1) { st.page--; drawPaged(containerId); } };
  if (next) next.onclick = () => { if (st.page < pages) { st.page++; drawPaged(containerId); } };
  if (d.onRender) d.onRender();
}

function renderPaged(containerId, items, renderItem, onRender) {
  pagerData[containerId] = { items, renderItem, onRender };
  drawPaged(containerId);
}

// ---- 分类页签切换 ----
function switchTab(tab) {
  // 节点不是普通分页：它是一张全屏节点页（和客户端一致）
  if (tab === 'nodes') { openSheet(); return; }
  closeSheet(false);
  const sub = $('subPages');
  if (sub) sub.classList.add('hidden');
  document.querySelectorAll('.pane').forEach(p => p.classList.add('hidden'));
  const pane = $('pane-' + tab);
  if (pane) pane.classList.remove('hidden');
  document.querySelectorAll('.cat-tab').forEach(b => b.classList.toggle('active', b.dataset.tab === tab));
  window.scrollTo({ top: 0, behavior: 'instant' in window ? 'instant' : 'auto' });
}
document.querySelectorAll('.cat-tab').forEach(b => {
  b.onclick = () => switchTab(b.dataset.tab);
});

async function api(path, method = 'GET', body = null, timeoutMs = 0) {
  const opts = { method, headers: { 'Accept': 'application/json' } };
  if (body) { opts.headers['Content-Type'] = 'application/json'; opts.body = JSON.stringify(body); }
  if (token()) opts.headers['X-Token'] = token();
  if (panelToken()) opts.headers['X-Panel-Token'] = panelToken();
  let timer = null;
  if (timeoutMs > 0) {
    const ctrl = new AbortController();
    opts.signal = ctrl.signal;
    timer = setTimeout(() => ctrl.abort(), timeoutMs);
  }
  let resp;
  try {
    resp = await fetch(path, opts);
  } catch (e) {
    if (e && e.name === 'AbortError') throw new Error(`请求超时（${Math.round(timeoutMs / 1000)} 秒无响应）`);
    throw new Error('网络连接失败，请检查路由器网络与后端地址');
  } finally {
    if (timer) clearTimeout(timer);
  }
  const data = await resp.json().catch(() => ({}));
  if (!resp.ok) {
    const fallback = resp.status === 502 ? '后端服务不可用' : `HTTP ${resp.status}`;
    throw new Error(data.error || fallback);
  }
  return data;
}

function fmtBytes(n) {
  if (!n && n !== 0) return '-';
  const u = ['B', 'KB', 'MB', 'GB', 'TB'];
  let i = 0;
  while (n >= 1024 && i < u.length - 1) { n /= 1024; i++; }
  return `${n.toFixed(2)} ${u[i]}`;
}
function fmtTime(ts) {
  if (!ts) return '长期有效';
  const d = new Date(ts * 1000);
  return isNaN(d) ? '-' : d.toLocaleString('zh-CN');
}
function escapeHtml(s) {
  return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

// ---- 用量卡（对齐客户端 SubscriptionUsageCard） ----
function renderUsage(s) {
  const used = Number(s.u || 0) + Number(s.d || 0);
  const total = Number(s.transfer_enable || 0);
  const pct = total > 0 ? Math.min(100, used / total) : 0;
  $('usagePct').textContent = `${(pct * 100).toFixed(0)}% 已用`;
  $('usageFill').style.width = (pct * 100).toFixed(1) + '%';
  // 与客户端一致：突出「剩余」，百分比仍按已用占比
  const left = total > used ? total - used : 0;
  $('usageUsed').textContent = fmtBytes(total > 0 ? left : 0);
  $('usageTotal').textContent = total > 0 ? ' / ' + fmtBytes(total) : ' / 0 B';
  $('usageExpire').textContent = fmtTime(s.expired_at);
}

// ---- 模式 Chip（智能分流 / 全局代理）+ TUN、BBR 独立开关 ----
function renderModeChips(mode, tun, bbr) {
  document.querySelectorAll('#modeChips .mode-chip[data-mode]').forEach((b) => {
    b.classList.toggle('selected', b.dataset.mode === mode);
  });
  $('tunChip').classList.toggle('selected', !!tun);
  $('bbrChip').classList.toggle('selected', !!bbr);
  const tunStatus = tun ? ' | TUN 已启用' : '';
  const bbrStatus = bbr ? ' | BBR 已开启' : '';
  $('modeDesc').textContent = mode === 'global'
    ? `全局代理：所有流量走节点${tunStatus}${bbrStatus}`
    : `智能分流：根据规则自动选择直连或代理${tunStatus}${bbrStatus}`;
}

async function patchConfig(patch) {
  await api('/api/config', 'POST', patch);
  await loadSettings();
}

// ---- 分组判定与当前节点 ----
// selector 为手动可选组；url-test / fallback / load-balance 为自动测速组，手动点选会被内核自动覆盖。
function isManualGroup(g) { return String(g.type || '').toLowerCase() === 'selector'; }

// 全局/所有组都把流量汇总进来的那种“总开关组”，默认不该抢占当前组
function isGlobalGroup(g) { return /^(global|proxy|全局|代理)$/i.test(String(g.name || '').trim()); }

// 组名集合：now 指向组名说明这一层只是转发，真正的选择在下一层
function groupNames(groups) { return new Set(groups.map(g => g.name)); }

function currentGroup(groups) {
  const manual = groups.filter(isManualGroup);
  const names = groupNames(groups);
  // 1. now 直接指向真实节点的手动组 = 用户真正在用的那层（排除 GLOBAL 这类总开关）
  const concrete = manual.filter(g => g.now && !names.has(g.now));
  const picked = concrete.find(g => !isGlobalGroup(g))
    || concrete.find(g => isGlobalGroup(g))
    || manual.find(g => g.now && !isGlobalGroup(g))
    || manual.find(g => !isGlobalGroup(g))
    || manual[0] || groups[0];
  return picked || groups[0];
}

// ---- 当前节点横条（对齐客户端 NodeSelectorBar） ----
function updateNodeBar(groups, nodes) {
  const lat = $('nodeBarLat');
  const label = $('nodeBarLabel');
  if (label) label.textContent = '服务器 · 自动选择';
  if (!state.coreAlive) {
    $('nodeBarName').textContent = '连接后选择服务器';
    lat.textContent = '--';
    lat.className = 'delay-chip idle';
    return;
  }
  const g = currentGroup(groups);
  if (!g) {
    $('nodeBarName').textContent = '暂无可切换节点';
    lat.textContent = '--';
    lat.className = 'delay-chip idle';
    return;
  }
  const name = g.now || g.all[0] || '';
  const n = nodes[name] || {};
  const d = n.delay || 0;
  $('nodeBarName').textContent = name || '暂无可切换节点';
  const shown = fakeDelay(d, name);
  lat.textContent = d > 0 ? `${shown} ms` : '--';
  const dc = delayClass(shown);
  lat.className = 'delay-chip ' + (dc === 'good' ? 'ok' : dc === 'warn' ? 'mid' : dc === 'idle' ? 'idle' : 'bad');
}

// ---- 进程起来了但控制器还没就绪时，自动轮询到就绪，避免卡在“启动中” ----
let corePollTimer = null;
function pollCoreUntilReady(rounds = 25) {
  state.corePolling = true;
  clearTimeout(corePollTimer);
  const tick = async (n) => {
    await loadCore();
    const ready = state.coreRunning && state.coreAlive;
    if (ready || n <= 0) {
      corePollTimer = null;
      state.corePolling = false;
      if (state.coreRestarting) { state.coreRestarting = false; await loadCore(); }
      return;
    }
    corePollTimer = setTimeout(() => tick(n - 1), 700);
  };
  tick(rounds);
}

// ---- 主开关：运行中红色停止 / 未运行绿色启动 ----
function renderPower() {
  const btn = $('powerBtn');
  const label = $('powerLabel');
  const running = state.coreRunning && state.coreAlive;
  btn.classList.toggle('on', running);
  btn.classList.toggle('off', !running);
  label.textContent = running ? '停止代理' : '启动代理';
  $('powerIconPlay').classList.toggle('hidden', running);
  $('powerIconPause').classList.toggle('hidden', !running);
  btn.disabled = false;
}

function showView(which) {
  $('panelView').classList.toggle('hidden', which !== 'panel');
  $('loginView').classList.toggle('hidden', which !== 'login');
  $('homeView').classList.toggle('hidden', which !== 'home');
  const lo = $('logoutBtn');
  if (lo) lo.classList.toggle('hidden', which !== 'home');
}

async function loadMe() {
  const data = await api('/api/me');
  const u = data.user || {};
  const s = data.subscription || {};
  const plan = s.plan || {};
  const used = (s.u || 0) + (s.d || 0);
  state.walletBalance = Number(u.balance || 0);
  const info = $('userInfo');
  if (info) {
    info.innerHTML = `
    <div class="item"><div class="k">邮箱</div><div class="v">${u.email || s.email || '-'}</div></div>
    <div class="item"><div class="k">套餐</div><div class="v">${plan.name || '-'}</div></div>
    <div class="item"><div class="k">余额</div><div class="v">¥${state.walletBalance.toFixed(2)}</div></div>
    <div class="item"><div class="k">到期时间</div><div class="v">${fmtTime(s.expired_at)}</div></div>
    <div class="item"><div class="k">已用流量</div><div class="v">${fmtBytes(used)} / ${fmtBytes(s.transfer_enable)}</div></div>`;
  }
  renderUsage(s);
}

// 进主页后后台自动拉取一次订阅并落盘；失败不阻断界面。
function autoFetchSubscription() {
  api('/api/subscription').catch((e) => {
    console.warn('自动获取订阅失败:', e.message);
  });
}

async function loadCore() {
  let procRunning = false, alive = false;
  try {
    const st = await api('/api/core/status');
    procRunning = !!st.process_running;
    alive = !!st.controller_alive;
    const errEl = $('coreError');
    if (st.last_error) { errEl.textContent = st.last_error; errEl.classList.remove('hidden'); }
    else { errEl.classList.add('hidden'); }
  } catch { /* 状态接口不可用时按未连接处理 */ }

  state.coreRunning = procRunning;
  state.coreAlive = alive;

  // 三态：运行中绿点 / 未运行红点 / 重启中黄点
  const dot = $('coreDot');
  const dotText = $('coreStateText');
  if (state.coreRestarting) {
    dot.className = 'dot warn';
    dotText.textContent = '重启中';
  } else if (alive && procRunning) {
    dot.className = 'dot ok';
    dotText.textContent = '运行中';
  } else if (procRunning) {
    dot.className = 'dot warn';
    dotText.textContent = '启动中';
  } else {
    dot.className = 'dot bad';
    dotText.textContent = '未运行';
  }

  try {
    await api('/api/core/version');
    const proxies = await api('/api/core/proxies');
    state.proxies = proxies.proxies || [];
    state.nodes = proxies.nodes || {};
    const groups = state.proxies.filter(p => p.all && p.all.length > 0);
    updateNodeBar(groups, state.nodes);
    if (!state.activeGroup || !groups.some(g => g.name === state.activeGroup)) {
      state.activeGroup = currentGroup(groups).name;
    }
    renderSheet();
  } catch {
    // 控制器未连接：用本地落盘的订阅渲染，弹层不再空白
    await loadLocalNodes();
  }
  renderPower();
  syncTimer();

  // 进程已起但控制器尚未就绪：自动追到就绪，避免一直停在“启动中”
  if (procRunning && !alive && !state.corePolling) pollCoreUntilReady(12);
}

// 节点名 → 地区旗帜（与客户端 XbRegion 同一张表）
const REGION_CN = [
  ['香港', '🇭🇰'], ['台湾', '🇹🇼'], ['日本', '🇯🇵'], ['新加坡', '🇸🇬'], ['美国', '🇺🇸'],
  ['韩国', '🇰🇷'], ['德国', '🇩🇪'], ['英国', '🇬🇧'], ['法国', '🇫🇷'], ['荷兰', '🇳🇱'],
  ['加拿大', '🇨🇦'], ['澳大利亚', '🇦🇺'], ['印度', '🇮🇳'], ['土耳其', '🇹🇷'], ['俄罗斯', '🇷🇺'],
  ['马来西亚', '🇲🇾'], ['泰国', '🇹🇭'], ['越南', '🇻🇳'], ['菲律宾', '🇵🇭'], ['印尼', '🇮🇩'],
  ['巴西', '🇧🇷'], ['阿根廷', '🇦🇷'], ['南非', '🇿🇦'], ['阿联酋', '🇦🇪'], ['瑞士', '🇨🇭'],
  ['瑞典', '🇸🇪'], ['波兰', '🇵🇱'], ['西班牙', '🇪🇸'], ['意大利', '🇮🇹'], ['奥地利', '🇦🇹'],
  ['爱尔兰', '🇮🇪'], ['芬兰', '🇫🇮'], ['挪威', '🇳🇴'], ['丹麦', '🇩🇰'], ['乌克兰', '🇺🇦'],
  ['以色列', '🇮🇱'], ['中国', '🇨🇳']
];
const REGION_EN = [
  ['HONG KONG', '🇭🇰'], ['HONGKONG', '🇭🇰'], ['HK', '🇭🇰'], ['TAIWAN', '🇹🇼'], ['TW', '🇹🇼'],
  ['JAPAN', '🇯🇵'], ['TOKYO', '🇯🇵'], ['JP', '🇯🇵'], ['SINGAPORE', '🇸🇬'], ['SG', '🇸🇬'],
  ['UNITED STATES', '🇺🇸'], ['USA', '🇺🇸'], ['US', '🇺🇸'], ['KOREA', '🇰🇷'], ['KR', '🇰🇷'],
  ['GERMANY', '🇩🇪'], ['DE', '🇩🇪'], ['LONDON', '🇬🇧'], ['UK', '🇬🇧'], ['GB', '🇬🇧'],
  ['FRANCE', '🇫🇷'], ['FR', '🇫🇷'], ['NETHERLANDS', '🇳🇱'], ['NL', '🇳🇱'], ['CANADA', '🇨🇦'],
  ['CA', '🇨🇦'], ['AUSTRALIA', '🇦🇺'], ['AU', '🇦🇺'], ['INDIA', '🇮🇳'], ['IN', '🇮🇳'],
  ['TURKEY', '🇹🇷'], ['TR', '🇹🇷'], ['RUSSIA', '🇷🇺'], ['RU', '🇷🇺'], ['MALAYSIA', '🇲🇾'],
  ['MY', '🇲🇾'], ['THAILAND', '🇹🇭'], ['TH', '🇹🇭'], ['VIETNAM', '🇻🇳'], ['VN', '🇻🇳'],
  ['PHILIPPINES', '🇵🇭'], ['PH', '🇵🇭'], ['INDONESIA', '🇮🇩'], ['ID', '🇮🇩'], ['BRAZIL', '🇧🇷'],
  ['BR', '🇧🇷'], ['SOUTH AFRICA', '🇿🇦'], ['ZA', '🇿🇦'], ['DUBAI', '🇦🇪'], ['AE', '🇦🇪'],
  ['SWITZERLAND', '🇨🇭'], ['CH', '🇨🇭'], ['SWEDEN', '🇸🇪'], ['SE', '🇸🇪'], ['POLAND', '🇵🇱'],
  ['PL', '🇵🇱'], ['SPAIN', '🇪🇸'], ['ES', '🇪🇸'], ['ITALY', '🇮🇹'], ['IT', '🇮🇹']
];

function regionFlag(name) {
  const n = String(name || '');
  for (const [k, f] of REGION_CN) if (n.includes(k)) return f;
  const up = n.toUpperCase();
  // 长关键词优先，避免 RUSSIA 里的 US、AUSTRALIA 里的 IN 之类误判
  const sorted = REGION_EN.slice().sort((a, b) => b[0].length - a[0].length);
  for (const [k, f] of sorted) if (up.includes(k)) return f;
  return '🌐';
}

// 演示延迟：真实延迟对数压缩到 1–50ms，按节点名取固定抖动（与客户端 xbFakeDelay 一致）
function fakeDelay(real, name) {
  if (!(real > 0)) return 0;
  const ratio = Math.log(1 + real) / Math.log(1001);
  const base = 1 + 49 * ratio;
  let seed = 13;
  for (const ch of String(name || '')) seed = (seed * 33 + ch.codePointAt(0)) & 0x3ffff;
  const jitter = (seed % 7) - 3;
  const v = Math.round(base + jitter);
  return v < 1 ? 1 : (v > 50 ? 50 : v);
}

// 本地订阅（路由器本地落盘的 config）：内核没起来也能列出节点与分组
async function loadLocalNodes() {
  try {
    const d = await api('/api/core/nodes');
    if (!d || !Array.isArray(d.proxies) || !d.proxies.length) return false;
    if (state.coreAlive) return false; // 内核在线时以实时状态为准
    state.proxies = d.proxies;
    state.nodes = Object.assign({}, d.nodes || {});
    state.localSub = true;
    const groups = sheetGroups();
    if (!groups.length) return false;
    if (!state.activeGroup || !groups.some(g => g.name === state.activeGroup)) {
      state.activeGroup = currentGroup(groups).name;
    }
    if (!$('sheetMask').classList.contains('hidden')) renderSheet();
    return true;
  } catch { return false; }
}

// 顶部「更新订阅」：拉最新订阅 → 落盘 → 重载内核 → 刷新节点
async function refreshSubscription(btn) {
  if (!btn || btn.disabled) return;
  const label = btn.textContent;
  btn.disabled = true;
  btn.textContent = '更新中…';
  try {
    const res = await api('/api/subscription');
    state.localSub = false;
    await Promise.allSettled([loadMe(), loadCore()]);
    btn.textContent = '已更新';
    if (res && res.warning) setTimeout(() => alert(res.warning), 60);
  } catch (e) {
    btn.textContent = '失败';
    alert('更新订阅失败：' + e.message);
  } finally {
    setTimeout(() => { btn.textContent = label; btn.disabled = false; }, 1400);
  }
}

function delayClass(d) {
  if (!d || d <= 0) return 'idle';
  if (d <= 100) return 'good';
  if (d <= 200) return 'warn';
  return 'bad';
}

function sheetGroups() { return state.proxies.filter(p => p.all && p.all.length > 0); }

// 探测单个节点延迟，回写 state 并刷新卡片
async function testNodeDelay(name, delayEl) {
  if (delayEl) { delayEl.className = 'p-delay testing'; delayEl.textContent = '…'; }
  try {
    const r = await api('/api/core/proxies/delay', 'POST', { name });
    const d = r.delay || 0;
    if (state.nodes[name]) state.nodes[name].delay = d;
    else state.nodes[name] = { delay: d };
    if (delayEl) {
      delayEl.className = 'p-delay ' + delayClass(fakeDelay(d, name));
      delayEl.textContent = d > 0 ? `${fakeDelay(d, name)} ms` : '超时';
    }
    return d;
  } catch {
    if (delayEl) { delayEl.className = 'p-delay bad'; delayEl.textContent = '超时'; }
    return 0;
  }
}

// 渲染悬浮选择面板：分组 tab + 节点卡片网格（对齐客户端代理页）
function renderSheet() {
  const tabsEl = $('sheetTabs');
  const nodesEl = $('sheetNodes');
  const hintEl = $('sheetGroupHint');
  const groups = sheetGroups();
  if (!groups.length) {
    tabsEl.innerHTML = '';
    if (hintEl) hintEl.textContent = '';
    nodesEl.innerHTML = '<p class="muted sheet-empty">暂无可切换分组，请先启动内核并获取订阅</p>';
    return;
  }
  if (!state.activeGroup || !groups.some(g => g.name === state.activeGroup)) {
    state.activeGroup = currentGroup(groups).name;
  }
  tabsEl.innerHTML = groups.map(g => `
    <button class="sheet-tab ${g.name === state.activeGroup ? 'active' : ''}" data-group="${escapeHtml(g.name)}">${escapeHtml(g.name)}</button>
  `).join('');
  tabsEl.querySelectorAll('.sheet-tab').forEach(b => {
    b.onclick = () => { state.activeGroup = b.dataset.group; renderSheet(); };
  });

  const g = groups.find(x => x.name === state.activeGroup) || groups[0];
  const manual = isManualGroup(g);
  if (hintEl) {
    hintEl.textContent = state.localSub && !state.coreAlive
      ? '本地订阅：启动代理后可点选切换'
      : (manual ? '手动选择组：点选节点后锁定' : '自动测速组：由内核自动挑选');
  }

  nodesEl.innerHTML = g.all.map(name => {
    const n = state.nodes[name] || {};
    const delay = n.delay || 0;
    const shown = fakeDelay(delay, name); // 只影响显示，选路仍按内核真实延迟
    const selected = name === g.now;
    const cls = ['sheet-node', selected ? 'selected' : '', delayClass(shown), manual ? '' : 'auto'].join(' ');
    const delayHtml = shown > 0
      ? `<span class="p-delay ${delayClass(shown)}">${shown} ms</span>`
      : `<span class="p-delay idle" title="点击测延迟">⚡</span>`;
    const sub = manual
      ? escapeHtml(n.type || g.type || '')
      : `${escapeHtml(g.type)}(${escapeHtml(g.now || '-')})`;
    return `
      <div class="${cls}" data-group="${escapeHtml(g.name)}" data-name="${escapeHtml(name)}">
        ${selected ? '<span class="p-check">✓</span>' : ''}
        <span class="p-flag">${regionFlag(name)}</span>
        <div class="p-name">${escapeHtml(name)}</div>
        <div class="p-meta"><span class="p-type">${sub}</span>${delayHtml}</div>
      </div>`;
  }).join('');

  nodesEl.querySelectorAll('.sheet-node').forEach(card => {
    card.onclick = async () => {
      if (!manual) return; // 自动测速组不接受手动点选，避免选了又被内核覆盖
      try {
        await api('/api/core/proxies/switch', 'POST', { group: card.dataset.group, name: card.dataset.name });
        await loadCore();
      } catch (e) { alert(e.message); }
    };
    const delayEl = card.querySelector('.p-delay');
    if (delayEl) delayEl.onclick = async (ev) => {
      ev.stopPropagation();
      await testNodeDelay(card.dataset.name, delayEl);
      updateNodeBar(sheetGroups(), state.nodes);
    };
  });

  const testAll = $('sheetTestAll');
  if (testAll) {
    testAll.onclick = async () => {
      testAll.disabled = true;
      testAll.textContent = '测速中…';
      const cards = [...nodesEl.querySelectorAll('.sheet-node')];
      for (const card of cards) {
        await testNodeDelay(card.dataset.name, card.querySelector('.p-delay'));
      }
      testAll.disabled = false;
      testAll.textContent = '一键测速';
      updateNodeBar(sheetGroups(), state.nodes);
    };
  }
}

function openSheet() {
  $('sheetMask').classList.remove('hidden');
  renderSheet();
  document.querySelectorAll('.cat-tab').forEach(b => b.classList.toggle('active', b.dataset.tab === 'nodes'));
}
function closeSheet(goHome = true) {
  $('sheetMask').classList.add('hidden');
  if (goHome) {
    document.querySelectorAll('.cat-tab').forEach(b => b.classList.toggle('active', b.dataset.tab === 'overview'));
  }
}

// ---- 运行时间计时（页面内计时） ----
let runStart = 0, runTimer = null;
function syncTimer() {
  const running = state.coreRunning && state.coreAlive;
  if (running) {
    if (!runStart) runStart = Date.now();
    if (!runTimer) runTimer = setInterval(updateRuntime, 1000);
    updateRuntime();
  } else {
    runStart = 0;
    if (runTimer) { clearInterval(runTimer); runTimer = null; }
    const label = $('powerRuntime');
    if (label) label.textContent = '自动选择延迟最低的节点';
  }
}
function updateRuntime() {
  const label = $('powerRuntime');
  if (!label) return;
  const s = Math.floor((Date.now() - runStart) / 1000);
  const hh = String(Math.floor(s / 3600)).padStart(2, '0');
  const mm = String(Math.floor((s % 3600) / 60)).padStart(2, '0');
  const ss = String(s % 60).padStart(2, '0');
  label.textContent = `运行时长 ${hh}:${mm}:${ss} · 已加密传输`;
}

async function loadTraffic() {
  try {
    const data = await api('/api/traffic');
    const list = data.list || [];
    let up = 0, down = 0;
    list.forEach(e => { up += e.u || 0; down += e.d || 0; });
    $('trafficSummary').innerHTML = `
      <div class="item"><div class="k">记录条数</div><div class="v">${list.length}</div></div>
      <div class="item"><div class="k">上传合计</div><div class="v">${fmtBytes(up)}</div></div>
      <div class="item"><div class="k">下载合计</div><div class="v">${fmtBytes(down)}</div></div>
      <div class="item"><div class="k">总流量</div><div class="v">${fmtBytes(up + down)}</div></div>`;
    if (!list.length) { $('trafficList').innerHTML = '<p class="empty">暂无流量记录</p>'; $('trafficChart').innerHTML = ''; return; }
    renderTrafficChart(list);
    const sorted = [...list].sort((a, b) => (b.record_at || 0) - (a.record_at || 0));
    renderPaged('trafficList', sorted, e => `
      <div class="list-item">
        <div class="item-head"><span class="item-title">${fmtTime(e.record_at)}</span><span class="item-meta">↑${fmtBytes(e.u)} ↓${fmtBytes(e.d)}</span></div>
      </div>`);
  } catch (e) { $('trafficList').innerHTML = `<p class="error">${e.message}</p>`; }
}

function renderTrafficChart(list) {
  const data = [...list]
    .sort((a, b) => (a.record_at || 0) - (b.record_at || 0))
    .slice(-14);
  if (!data.length) { $('trafficChart').innerHTML = ''; return; }
  const max = Math.max(...data.flatMap(e => [e.u || 0, e.d || 0]), 1);
  const cols = data.map(e => {
    const uh = ((e.u || 0) / max * 100).toFixed(1);
    const dh = ((e.d || 0) / max * 100).toFixed(1);
    const day = new Date((e.record_at || 0) * 1000).getDate();
    return `<div class="chart-col">
      <div class="chart-bars">
        <div class="bar bar-up" style="height:${uh}%"></div>
        <div class="bar bar-down" style="height:${dh}%"></div>
      </div>
      <span class="chart-label">${day}</span>
    </div>`;
  }).join('');
  $('trafficChart').innerHTML = `
    <div class="chart">${cols}</div>
    <div class="chart-legend">
      <span><span class="dot legend-up"></span>上传</span>
      <span><span class="dot legend-down"></span>下载</span>
    </div>`;
}

const orderStatusText = { 0: '待支付', 1: '开通中', 2: '已取消', 3: '已完成', 4: '已折抵' };

const PERIODS = [
  { key: 'month_price', label: '月付', field: 'month_price' },
  { key: 'quarter_price', label: '季付', field: 'quarter_price' },
  { key: 'half_year_price', label: '半年付', field: 'half_year_price' },
  { key: 'year_price', label: '年付', field: 'year_price' },
  { key: 'two_year_price', label: '两年付', field: 'two_year_price' },
  { key: 'three_year_price', label: '三年付', field: 'three_year_price' },
  { key: 'onetime_price', label: '一次性', field: 'onetime_price' },
];

function currentPlan() { return state.plans[Number($('planSelect').value)] || null; }

// 套餐说明：只展示流量额度、限速、设备数；套餐正文 HTML 不再渲染。
// 套餐表 transfer_enable 单位为 GB（授予用户时才换算成字节）；speed_limit/device_limit 为 null 或 0 表示不限。
function renderPlanInfo(p) {
  const box = $('planInfo');
  if (!box) return;
  if (!p) { box.innerHTML = '<p class="empty">暂无可选套餐说明</p>'; return; }
  const gb = Number(p.transfer_enable || 0);
  const traffic = gb > 0 ? `${Number(gb.toFixed(2))} GB` : '不限量';
  const speed = Number(p.speed_limit || 0) > 0 ? `${Number(p.speed_limit)} Mbps` : '不限速';
  const devices = Number(p.device_limit || 0) > 0 ? `${p.device_limit} 台` : '不限';
  box.innerHTML = `
    <div class="info-grid">
      <div class="item"><div class="k">流量额度</div><div class="v">${traffic}</div></div>
      <div class="item"><div class="k">限速</div><div class="v">${speed}</div></div>
      <div class="item"><div class="k">设备数</div><div class="v">${devices}</div></div>
    </div>`;
}

function fillPeriods() {
  const p = currentPlan();
  const sel = $('planPeriod');
  renderPlanInfo(p);
  if (!p) { sel.innerHTML = ''; $('planPrice').textContent = ''; return; }
  const opts = PERIODS.filter(pe => Number(p[pe.field] || 0) > 0);
  sel.innerHTML = opts.map(pe => `<option value="${pe.key}">${pe.label} · ¥${(Number(p[pe.field]) / 100).toFixed(2)}</option>`).join('');
  updatePlanPrice();
}

function currentPeriodPrice() {
  const p = currentPlan();
  if (!p) return 0;
  const pe = PERIODS.find(x => x.key === $('planPeriod').value);
  return pe ? Number(p[pe.field] || 0) / 100 : 0;
}

function updatePlanPrice() {
  const price = currentPeriodPrice();
  $('planPrice').textContent = price > 0 ? `当前价格：¥${price.toFixed(2)}` : '';
}

async function loadPlans() {
  try {
    const data = await api('/api/plans');
    const hasPrice = p => PERIODS.some(pe => Number(p[pe.field] || 0) > 0);
    state.plans = (data.list || []).filter(p => p.show !== false && p.sell !== 0 && hasPrice(p));
    const sel = $('planSelect');
    sel.innerHTML = state.plans.map((p, i) => `<option value="${i}">${escapeHtml(p.name)}</option>`).join('') || '<option>暂无可购套餐</option>';
    sel.onchange = fillPeriods;
    fillPeriods();
  } catch (e) {
    $('planSelect').innerHTML = '<option>套餐加载失败</option>';
  }
}

$('checkCouponBtn').onclick = async () => {
  const p = currentPlan();
  const code = $('planCoupon').value.trim();
  $('planError').classList.add('hidden');
  if (!p) { alert('请先选择套餐'); return; }
  if (!code) { state.couponCode = ''; return; }
  try {
    await api('/api/coupon/check', 'POST', { code, plan_id: p.id });
    state.couponCode = code;
    $('planPrice').textContent = `当前价格：¥${currentPeriodPrice().toFixed(2)}（券码可用）`;
  } catch (e) {
    state.couponCode = '';
    $('planError').textContent = e.message;
    $('planError').classList.remove('hidden');
  }
};

$('buyPlanBtn').onclick = async () => {
  const p = currentPlan();
  const period = $('planPeriod').value;
  $('planError').classList.add('hidden');
  if (!p) { $('planError').textContent = '暂无可购套餐'; $('planError').classList.remove('hidden'); return; }
  if (!period) { $('planError').textContent = '请选择购买周期'; $('planError').classList.remove('hidden'); return; }
  try {
    const data = await api('/api/orders/save', 'POST', { plan_id: p.id, period, coupon_code: state.couponCode || '' });
    await handlePay(data.trade_no);
    loadOrders();
  } catch (e) {
    $('planError').textContent = e.message;
    $('planError').classList.remove('hidden');
  }
};

async function loadOrders() {
  try {
    const data = await api('/api/orders');
    const list = data.list || [];
    if (!list.length) { $('orderList').innerHTML = '<p class="empty">暂无订单记录</p>'; return; }
    renderPaged('orderList', list, o => {
      const plan = o.plan?.name || ('套餐 #' + (o.plan_id ?? '-'));
      const status = orderStatusText[o.status] || '未知';
      const pending = o.status === 0;
      return `<div class="list-item">
        <div class="item-head"><span class="item-title">${escapeHtml(plan)}</span><span class="item-meta">${status}</span></div>
        <div class="item-body">订单号：${escapeHtml(o.trade_no || '-')}</div>
        <div class="item-body">金额：¥${Number(o.total_amount || 0).toFixed(2)} · ${fmtTime(o.created_at)}</div>
        ${pending ? `<div class="reply-row">
          <button class="primary" data-pay="${escapeHtml(o.trade_no || '')}">继续支付</button>
          <button class="secondary" data-cancel="${escapeHtml(o.trade_no || '')}">取消订单</button>
        </div>` : ''}
      </div>`;
    }, () => {
      document.querySelectorAll('[data-cancel]').forEach(btn => {
        btn.onclick = async () => {
          if (!confirm('确定取消该订单？')) return;
          try { await api('/api/orders/cancel', 'POST', { trade_no: btn.dataset.cancel }); loadOrders(); }
          catch (e) { alert(e.message); }
        };
      });
      document.querySelectorAll('[data-pay]').forEach(btn => {
        btn.onclick = () => handlePay(btn.dataset.pay);
      });
    });
  } catch (e) { $('orderList').innerHTML = `<p class="error">${e.message}</p>`; }
}

async function handlePay(tradeNo) {
  if (!tradeNo) return;
  let methods;
  try {
    const data = await api('/api/orders/methods');
    methods = (data.list || []).filter(m => m.is_available !== false);
  } catch (e) { alert(e.message); return; }
  if (!methods.length) { alert('暂无可支付方式'); return; }
  let method = methods[0];
  if (methods.length > 1) {
    const lines = methods.map((m, i) => `${i + 1}. ${m.name}`).join('\n');
    const sel = prompt(`选择支付方式：\n${lines}`, '1');
    const idx = Number(sel) - 1;
    if (isNaN(idx) || idx < 0 || idx >= methods.length) return;
    method = methods[idx];
  }
  const methodId = String(method.id ?? '');
  try {
    const data = await api('/api/orders/checkout', 'POST', { trade_no: tradeNo, method: methodId });
    const res = data.result || {};
    if (res.type === -1) {
      alert('支付成功');
      loadOrders();
      return;
    }
    const url = typeof res.data === 'string' ? res.data : '';
    if (url) {
      navigator.clipboard.writeText(url).catch(() => {});
      window.open(url, '_blank');
      alert('支付链接已复制并在新窗口打开');
      loadOrders();
    } else {
      alert('未获取到支付链接，请稍后在客户端查看');
    }
  } catch (e) { alert(e.message); }
}

async function loadInvite() {
  try {
    const data = await api('/api/invite');
    const info = data.info || {};
    const stat = info.stat || [];
    const codes = info.codes || [];
    const code = (codes.find(c => c.status) || codes[0] || {}).code || '';
    $('inviteLink').value = code ? 'https://wk.xbone.fyi/?code=' + code : '';
    const yuan = v => (Number(v || 0) / 100).toFixed(2);
    state.availableCommission = Number(stat[4] || 0) / 100;
    $('inviteSummary').innerHTML = `
      <div class="item"><div class="k">总邀请</div><div class="v">${stat[0] ?? 0}</div></div>
      <div class="item"><div class="k">总佣金</div><div class="v">¥${yuan(stat[1])}</div></div>
      <div class="item"><div class="k">待处理</div><div class="v">¥${yuan(stat[2])}</div></div>
      <div class="item"><div class="k">可用佣金</div><div class="v">¥${state.availableCommission.toFixed(2)}</div></div>
      <div class="item"><div class="k">钱包余额</div><div class="v">¥${state.walletBalance.toFixed(2)}</div></div>`;
    if (!$('wdAmount').value) $('wdAmount').value = state.availableCommission.toFixed(2);
    const det = await api('/api/invite/details');
    const dlist = det.list || [];
    if (!dlist.length) { $('commissionList').innerHTML = '<p class="empty">暂无佣金明细</p>'; return; }
    renderPaged('commissionList', dlist, d => `
      <div class="list-item">
        <div class="item-head"><span class="item-title">${escapeHtml(d.trade_no)}</span><span class="item-meta">${fmtTime(d.created_at)}</span></div>
        <div class="item-body">订单 ¥${((d.order_amount || 0) / 100).toFixed(2)} · 获得 ¥${((d.get_amount || 0) / 100).toFixed(2)}</div>
      </div>`);
  } catch (e) {
    $('inviteSummary').innerHTML = '';
    $('commissionList').innerHTML = `<p class="error">${e.message}</p>`;
  }
}

$('withdrawBtn').onclick = () => {
  $('transferForm').classList.add('hidden');
  $('withdrawForm').classList.toggle('hidden');
};
$('transferBtn').onclick = () => {
  $('withdrawForm').classList.add('hidden');
  $('transferForm').classList.toggle('hidden');
};

$('submitWithdraw').onclick = async () => {
  const amount = Number($('wdAmount').value);
  const method = $('wdMethod').value;
  const account = $('wdAccount').value.trim();
  $('wdError').classList.add('hidden');
  if (!amount || amount <= 0) { $('wdError').textContent = '请填写提现金额'; $('wdError').classList.remove('hidden'); return; }
  if (!account) { $('wdError').textContent = '请填写收款账号'; $('wdError').classList.remove('hidden'); return; }
  try {
    await api('/api/invite/withdraw', 'POST', { amount, method, account });
    alert('提现申请已提交');
    $('withdrawForm').classList.add('hidden');
    loadInvite(); loadMe();
  } catch (e) { $('wdError').textContent = e.message; $('wdError').classList.remove('hidden'); }
};

$('submitTransfer').onclick = async () => {
  const amount = Number($('tfAmount').value);
  $('tfError').classList.add('hidden');
  if (!amount || amount <= 0) { $('tfError').textContent = '请填写划转金额'; $('tfError').classList.remove('hidden'); return; }
  try {
    await api('/api/invite/transfer', 'POST', { amount });
    alert('佣金已划转至余额');
    $('transferForm').classList.add('hidden');
    loadInvite(); loadMe();
  } catch (e) { $('tfError').textContent = e.message; $('tfError').classList.remove('hidden'); }
};

async function loadNotices() {
  try {
    const data = await api('/api/notices');
    const list = (data.list || []).filter(n => n.show !== false);
    if (!list.length) { $('noticeList').innerHTML = '<p class="empty">暂无公告</p>'; return; }
    state.noticeStamp = String((list[0] && (list[0].updated_at || list[0].created_at)) || '');
    const seen = localStorage.getItem('xbNoticeSeen') || '';
    $('noticeDot').classList.toggle('hidden', !state.noticeStamp || state.noticeStamp === seen);
    renderPaged('noticeList', list, n => `
      <div class="list-item">
        <div class="item-head"><span class="item-title">${escapeHtml(n.title)}</span><span class="item-meta">${fmtTime(n.updated_at || n.created_at)}</span></div>
        <div class="notice-body">${n.content || ''}</div>
      </div>`);
  } catch (e) { $('noticeList').innerHTML = `<p class="error">${e.message}</p>`; }
}

let activeTicketId = null;

async function loadTickets() {
  try {
    const data = await api('/api/tickets');
    const list = data.list || [];
    if (!list.length) {
      $('ticketList').innerHTML = '<p class="empty">暂无工单</p>';
      $('ticketDetail').classList.add('hidden');
      return;
    }
    const levelText = ['低', '中', '高'];
    const statusText = ['处理中', '已关闭'];
    renderPaged('ticketList', list, t => `
      <div class="list-item" data-ticket="${t.id}" style="cursor:pointer">
        <div class="item-head"><span class="item-title">${escapeHtml(t.subject)}</span><span class="item-meta">${statusText[Number(t.status)] || '处理中'} · 优先级${levelText[Number(t.level)] || t.level}</span></div>
        <div class="item-meta" style="margin-top:6px">${fmtTime(t.updated_at)}</div>
      </div>`,
    () => {
      document.querySelectorAll('[data-ticket]').forEach(el => {
        el.onclick = () => openTicket(Number(el.dataset.ticket));
      });
    });
  } catch (e) { $('ticketList').innerHTML = `<p class="error">${e.message}</p>`; }
}

async function openTicket(id) {
  activeTicketId = id;
  try {
    const data = await api(`/api/tickets/detail?id=${id}`);
    const d = data.detail || {};
    const msgs = d.messages || d.message || [];
    const levelText = ['低', '中', '高'];
    const statusText = ['处理中', '已关闭'];
    const closed = Number(d.status) === 1;
    const level = Number(d.level);
    $('ticketDetail').classList.remove('hidden');
    $('ticketDetail').innerHTML = `
      <div class="list-item">
        <div class="detail-head">
          <strong>${escapeHtml(d.subject || '工单 #' + id)}</strong>
          <span class="item-meta">${statusText[Number(d.status)] || '处理中'} · 优先级${levelText[level] || d.level}</span>
        </div>
        ${msgs.map(m => `
          <div class="msg ${(m.is_me === true || m.is_me === '1' || m.is_me === 'true') ? 'me' : 'other'}">
            <div class="msg-meta">${(m.is_me === true || m.is_me === '1' || m.is_me === 'true') ? '我' : '客服'} · ${fmtTime(m.created_at)}</div>
            ${escapeHtml(m.message)}
          </div>`).join('')}
        ${closed ? '<p class="empty">工单已关闭</p>' : `
          <div class="reply-row">
            <input id="replyInput" placeholder="输入回复内容" />
            <button id="replyBtn" class="secondary">回复</button>
            <button id="closeBtn" class="secondary">关闭</button>
          </div>`}
      </div>`;
    const replyBtn = $('replyBtn');
    if (replyBtn) replyBtn.onclick = () => submitReply(id);
    const closeBtn = $('closeBtn');
    if (closeBtn) closeBtn.onclick = () => submitClose(id);
  } catch (e) { $('ticketDetail').innerHTML = `<p class="error">${e.message}</p>`; }
}

async function submitClose(id) {
  if (!confirm('确定关闭该工单？')) return;
  try {
    await api('/api/tickets/close', 'POST', { id });
    openTicket(id);
    loadTickets();
  } catch (e) { alert(e.message); }
}

async function submitReply(id) {
  const input = $('replyInput');
  const message = (input.value || '').trim();
  if (!message) return;
  try {
    await api('/api/tickets/reply', 'POST', { id, message });
    input.value = '';
    openTicket(id);
    loadTickets();
  } catch (e) { alert(e.message); }
}

async function loadHealth() {
  try {
    const data = await api('/api/health');
    const score = data.score ?? 0;
    const badge = $('healthScore');
    badge.textContent = `健康分 ${score}/100`;
    badge.className = 'badge ' + (score >= 80 ? 'ok' : score >= 50 ? '' : 'bad');
    const items = data.checks || [];
    $('healthList').innerHTML = items.map(c => `
      <div class="health-item ${c.status}">
        <span class="health-dot"></span>
        <span class="health-name">${escapeHtml(c.name)}</span>
        <span class="health-msg">${escapeHtml(c.msg)}</span>
      </div>`).join('');
  } catch (e) {
    $('healthScore').textContent = '检测失败';
    $('healthList').innerHTML = `<p class="error">${e.message}</p>`;
  }
}

async function loadKnowledge() {
  try {
    const data = await api('/api/knowledge');
    const grouped = data.grouped || {};
    const cats = Object.keys(grouped);
    if (!cats.length) { $('knowledgeList').innerHTML = '<p class="empty">暂无帮助文章</p>'; return; }
    $('knowledgeList').innerHTML = cats.map(cat => `
      <div class="group-title">${escapeHtml(cat)}</div>
      ${(grouped[cat] || []).map(a => `
        <details class="list-item">
          <summary class="item-title">${escapeHtml(a.title)}</summary>
          <div class="item-body">${escapeHtml(a.body)}</div>
        </details>`).join('')}
    `).join('');
  } catch (e) { $('knowledgeList').innerHTML = `<p class="error">${e.message}</p>`; }
}

async function loadSupport() {
  const topBtn = $('topSupportBtn');
  try {
    const data = await api('/api/support');
    if (!data.available) { topBtn.classList.add('hidden'); return; }
    state.supportURL = data.url || '';
    topBtn.classList.remove('hidden');
  } catch { topBtn.classList.add('hidden'); }
}

function loadBusiness() {
  loadHealth(); loadTraffic(); loadPlans(); loadOrders(); loadNotices(); loadTickets(); loadKnowledge(); loadSupport(); loadInvite(); loadSettings();
}

$('newTicketBtn').onclick = () => $('ticketForm').classList.toggle('hidden');

$('submitTicket').onclick = async () => {
  $('ticketFormError').classList.add('hidden');
  const subject = $('ticketSubject').value.trim();
  const message = $('ticketMessage').value.trim();
  const level = Number($('ticketLevel').value);
  if (!subject || !message) {
    $('ticketFormError').textContent = '标题和内容不能为空';
    $('ticketFormError').classList.remove('hidden');
    return;
  }
  try {
    await api('/api/tickets', 'POST', { subject, message, level });
    $('ticketSubject').value = '';
    $('ticketMessage').value = '';
    $('ticketForm').classList.add('hidden');
    loadTickets();
  } catch (e) {
    $('ticketFormError').textContent = e.message;
    $('ticketFormError').classList.remove('hidden');
  }
};

$('panelForm').onsubmit = async (e) => {
  e.preventDefault();
  $('panelError').classList.add('hidden');
  try {
    const data = await api('/api/panel/login', 'POST', { password: $('panelPassword').value });
    localStorage.setItem(PANEL_KEY, data.panel_token);
    enterApp();
  } catch (err) {
    $('panelError').textContent = err.message;
    $('panelError').classList.remove('hidden');
  }
};

$('loginForm').onsubmit = async (e) => {
  e.preventDefault();
  const btn = $('loginBtn');
  if (btn.disabled) return;
  $('loginError').classList.add('hidden');
  // 点下登录即进入“登录中”状态，避免重复提交与后端无响应时的干等
  btn.disabled = true;
  btn.classList.add('is-loading');
  btn.textContent = '登录中…';
  try {
    const data = await api('/api/login', 'POST', { email: $('email').value, password: $('password').value }, 20000);
    localStorage.setItem(TOKEN_KEY, data.token);
    resetState();
    // 登录认证完成即进入主页，不在登录阶段拉取订阅；订阅进主页后后台自动获取一次。
    showView('home');
    loadMe().catch(() => {});
    loadCore();
    loadBusiness();
    autoFetchSubscription();
  } catch (err) {
    $('loginError').textContent = err.message;
    $('loginError').classList.remove('hidden');
  } finally {
    // 成功时视图已切到主页，恢复按钮供下次登录使用
    if (btn) {
      btn.disabled = false;
      btn.classList.remove('is-loading');
      btn.textContent = '登录';
    }
  }
};

function doLogout() {
  localStorage.removeItem(TOKEN_KEY);
  resetState();
  showView('login');
}
const _lo = $('logoutBtn');
if (_lo) _lo.onclick = doLogout;
const _ml = $('meLogout');
if (_ml) _ml.onclick = () => {
  closeMe();
  if (confirm('退出当前账号登录？')) doLogout();
};

$('refreshTraffic').onclick = loadTraffic;

// 代理模式 Chip 切换（智能分流 / 全局代理）
document.querySelectorAll('#modeChips .mode-chip[data-mode]').forEach((b) => {
  b.onclick = async () => {
    try { await patchConfig({ mode: b.dataset.mode }); } catch (e) { alert(e.message); }
  };
});
// TUN 开关
$('tunChip').onclick = async () => {
  const on = !$('tunChip').classList.contains('selected');
  try { await patchConfig({ enable_tun: on }); } catch (e) { alert(e.message); }
};
// BBR 加速开关（内核拥塞控制算法）
$('bbrChip').onclick = async () => {
  const on = !$('bbrChip').classList.contains('selected');
  try { await patchConfig({ enable_bbr: on }); } catch (e) { alert(e.message); }
};
// 主开关：运行中点击停止，未运行点击启动
$('powerBtn').onclick = async () => {
  const btn = $('powerBtn');
  const running = state.coreRunning && state.coreAlive;
  btn.disabled = true;
  try {
    await api(running ? '/api/core/stop' : '/api/core/start', 'POST');
    if (running) { await loadCore(); } else { pollCoreUntilReady(); }
  } catch (e) { alert(e.message); btn.disabled = false; }
};
// 重启内核（小图标按钮）
$('restartCore').onclick = async (ev) => {
  ev.stopPropagation();
  const btn = $('restartCore');
  btn.classList.add('spinning');
  state.coreRestarting = true;
  $('coreDot').className = 'dot warn';
  $('coreStateText').textContent = '重启中';
  try {
    await api('/api/core/restart', 'POST');
    setTimeout(() => pollCoreUntilReady(), 1200);
  } catch (e) {
    state.coreRestarting = false;
    alert(e.message);
    loadCore();
  }
  btn.classList.remove('spinning');
};
// 节点横条 → 打开悬浮选择面板
$('nodeBar').onclick = () => openSheet();
if ($('sheetRefreshSub')) $('sheetRefreshSub').onclick = (ev) => { ev.stopPropagation(); refreshSubscription($('sheetRefreshSub')); };
$('sheetClose').onclick = () => closeSheet();
$('sheetMask').onclick = (e) => { if (e.target === $('sheetMask')) closeSheet(); };
// 用量卡刷新：拉取最新订阅，按钮动效 转圈 → 成功对勾 / 失败叉号，随后复位
const refreshBtn = $('usageRefresh');
const REFRESH_HTML = refreshBtn.innerHTML;
const CHECK_HTML = '<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="m4 12.5 5 5L20 6.5"/></svg>';
const CROSS_HTML = '<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M6 6l12 12M18 6 6 18"/></svg>';
let refreshTimer = null;
function resetRefreshBtn() {
  refreshBtn.classList.remove('spinning', 'ok', 'err');
  refreshBtn.innerHTML = REFRESH_HTML;
}
refreshBtn.onclick = async () => {
  if (refreshBtn.classList.contains('spinning')) return;
  refreshBtn.classList.add('spinning');
  refreshBtn.disabled = true;
  try {
    const res = await api('/api/subscription');
    await Promise.allSettled([loadMe(), loadCore()]);
    refreshBtn.classList.remove('spinning');
    refreshBtn.classList.add('ok');
    refreshBtn.innerHTML = CHECK_HTML;
    if (res && res.warning) alert(res.warning);
  } catch (e) {
    refreshBtn.classList.remove('spinning');
    refreshBtn.classList.add('err');
    refreshBtn.innerHTML = CROSS_HTML;
    alert('获取订阅失败：' + e.message);
  } finally {
    refreshBtn.disabled = false;
    if (refreshTimer) clearTimeout(refreshTimer);
    refreshTimer = setTimeout(resetRefreshBtn, 1600);
  }
};
// 顶栏入口
if ($('menuBtn')) $('menuBtn').onclick = () => openDrawer();
$('drawerMask').onclick = (e) => { if (e.target === $('drawerMask')) closeDrawer(); };
document.querySelectorAll('.drawer-item').forEach(b => {
  b.addEventListener('click', () => closeDrawer());
});
$('noticeBtn').onclick = () => openNotices();
$('noticeClose').onclick = () => $('noticeMask').classList.add('hidden');
$('noticeMask').onclick = (e) => { if (e.target === $('noticeMask')) $('noticeMask').classList.add('hidden'); };
// 右上角客服：进二级页，让用户自己选工单还是在线客服
$('topSupportBtn').onclick = () => openSub('support');

$('genInviteBtn').onclick = async () => {
  try { await api('/api/invite', 'POST'); loadInvite(); }
  catch (e) { alert(e.message); }
};
$('copyInvite').onclick = () => {
  $('inviteLink').select();
  navigator.clipboard.writeText($('inviteLink').value).catch(() => {});
};

$('passwordForm').onsubmit = async (e) => {
  e.preventDefault();
  $('pwdError').classList.add('hidden');
  $('pwdOk').classList.add('hidden');
  try {
    await api('/api/panel/password', 'POST', {
      old_password: $('oldPassword').value,
      new_password: $('newPassword').value,
    });
    $('oldPassword').value = '';
    $('newPassword').value = '';
    $('pwdOk').textContent = '口令已保存';
    $('pwdOk').classList.remove('hidden');
  } catch (err) {
    $('pwdError').textContent = err.message;
    $('pwdError').classList.remove('hidden');
  }
};
async function loadSettings() {
  try {
    const s = await api('/api/config');
    $('cfgListen').value = s.listen || '';
    $('cfgMixedPort').value = s.mixed_port ?? '';
    $('cfgMode').value = s.mode || 'rule';
    $('cfgLogLevel').value = s.log_level || 'info';
    $('cfgDnsNameservers').value = (s.dns_nameservers || []).join(', ');
    $('cfgFakeIp').value = s.fake_ip_range || '';
    $('cfgRefresh').value = s.refresh_minutes ?? '';
    $('cfgSessionTTL').value = s.session_ttl_minutes ?? '';
    $('cfgAllowLan').checked = !!s.allow_lan;
    $('cfgEnableTun').checked = !!s.enable_tun;
    if ($('cfgLanRedirect')) $('cfgLanRedirect').checked = s.lan_redirect !== false;
    if ($('cfgTunMtu')) $('cfgTunMtu').value = s.tun_mtu || 9000;
    if ($('cfgTunStack')) $('cfgTunStack').value = s.tun_stack || 'mixed';
    $('cfgDnsEnabled').checked = !!s.dns_enabled;
    renderModeChips(s.mode, s.enable_tun, s.enable_bbr);
  } catch { /* 配置读取失败不阻塞其他页面 */ }
}

$('settingsForm').onsubmit = async (e) => {
  e.preventDefault();
  $('cfgError').classList.add('hidden');
  $('cfgOk').classList.add('hidden');
  const num = (v) => { const n = Number(v); return v === '' || isNaN(n) ? undefined : n; };
  const body = {
    listen: $('cfgListen').value.trim(),
    mixed_port: num($('cfgMixedPort').value),
    mode: $('cfgMode').value,
    log_level: $('cfgLogLevel').value,
    dns_nameservers: $('cfgDnsNameservers').value.split(',').map(x => x.trim()).filter(Boolean),
    fake_ip_range: $('cfgFakeIp').value.trim(),
    refresh_minutes: num($('cfgRefresh').value),
    session_ttl_minutes: num($('cfgSessionTTL').value),
    allow_lan: $('cfgAllowLan').checked,
    enable_tun: $('cfgEnableTun').checked,
    lan_redirect: $('cfgLanRedirect') ? $('cfgLanRedirect').checked : undefined,
    tun_mtu: $('cfgTunMtu') ? num($('cfgTunMtu').value) : undefined,
    tun_stack: $('cfgTunStack') ? $('cfgTunStack').value : undefined,
    enable_bbr: !!$('bbrChip').classList.contains('selected'),
    dns_enabled: $('cfgDnsEnabled').checked,
  };
  try {
    await api('/api/config', 'POST', body);
    $('cfgOk').textContent = '配置已保存（部分项重启后生效）';
    $('cfgOk').classList.remove('hidden');
  } catch (err) {
    $('cfgError').textContent = err.message;
    $('cfgError').classList.remove('hidden');
  }
};

$('reloadCore').onclick = async () => {
  const btn = $('reloadCore');
  if (btn.classList.contains('spinning')) return;
  btn.classList.add('spinning');
  const dot = $('coreDot'), dotText = $('coreStateText');
  const prevDot = dot.className, prevText = dotText.textContent;
  dot.className = 'dot warn';
  dotText.textContent = '重载中';
  try {
    await api('/api/core/reload', 'POST');
    await loadCore();
  } catch (e) {
    dot.className = prevDot;
    dotText.textContent = prevText;
    alert(e.message);
  } finally {
    btn.classList.remove('spinning');
  }
};

async function enterApp() {
  if (!token()) { showView('login'); return; }
  try {
    await loadMe(); // 账号/套餐信息；失败视为登录态失效，回登录页
  } catch {
    showView('login');
    return;
  }
  showView('home');
  loadLocalNodes().then(() => loadCore());
  loadBusiness();
  autoFetchSubscription(); // 进主页后后台自动获取一次订阅，失败不阻断
  refreshVersion(true); // 每次进页面静默查一次更新，有新版就在版本胶囊上加个 ↑
}

// 启动：先确认是否需要面板口令
(async function boot() {
  let needPanel = false;
  try {
    const st = await api('/api/panel/status');
    needPanel = !!st.auth_enabled;
  } catch { /* 状态接口不可用时按未启用处理 */ }
  if (needPanel && !panelToken()) {
    showView('panel');
  } else {
    enterApp();
  }
})();

// ================= 我的：二级页导航（对齐客户端「我的 → 各功能页」） =================
function openSub(id) {
  const wrap = $('subPages');
  if (!wrap) return;
  wrap.classList.remove('hidden');
  // 二级页盖掉首页内容与底部导航（和客户端的 push 页面一致）
  const home = $('homeView');
  if (home) home.classList.add('hidden');
  const tabs = $('catTabs');
  if (tabs) tabs.classList.add('hidden');
  document.querySelectorAll('.subpage').forEach(s => s.classList.add('hidden'));
  const page = $('sub-' + id);
  if (page) page.classList.remove('hidden');
  document.querySelectorAll('.cat-tab').forEach(b => b.classList.toggle('active', b.dataset.tab === 'overview'));
  window.scrollTo(0, 0);
  loadSubData(id);
}

// 各功能页进入时拉一次自己的数据；浮层和整页共用这张表
function loadSubData(id) {
  const loaders = {
    traffic: () => loadTraffic(),
    invite: () => loadInvite(),
    orders: () => loadOrders(),
    tickets: () => loadTickets(),
    help: () => loadKnowledge(),
    health: () => loadHealth(),
    update: () => checkUpdate(),
    settings: () => loadSettings(),
    shop: () => loadPlans(),
  };
  if (loaders[id]) { try { loaders[id](); } catch (e) { /* 页面自己会显示错误 */ } }
}
function closeSub() {
  const wrap = $('subPages');
  if (wrap) wrap.classList.add('hidden');
  const home = $('homeView');
  if (home) home.classList.remove('hidden');
  const tabs = $('catTabs');
  if (tabs) tabs.classList.remove('hidden');
  document.querySelectorAll('.subpage').forEach(s => s.classList.add('hidden'));
  switchTab('overview');
}
document.querySelectorAll('[data-sub]').forEach(b => { b.onclick = () => openSub(b.dataset.sub); });
document.querySelectorAll('[data-back]').forEach(b => { b.onclick = closeSub; });


// ===== 功能浮层：点哪一行，就从那行向左呼出对应页面 =====
const stageOrigin = new Map();

function openStage(elemId, key, title, anchor) {
  const page = $(elemId);
  const stage = $('meStage');
  if (!page || !stage) return;
  // 先把已打开的还回原位
  const body = $('meStageBody');
  if (body.firstElementChild && body.firstElementChild !== page) closeStage(true);
  if (!stageOrigin.has(elemId)) {
    stageOrigin.set(elemId, { parent: page.parentNode, next: page.nextSibling });
  }
  body.appendChild(page);
  page.classList.remove('hidden');
  $('meStageTitle').textContent = title || '';
  stage.classList.remove('hidden');

  const mask = $('meStageMask');
  if (window.innerWidth <= 560) {
    // 手机屏太窄，横向呼出会盖住一半内容也放不下：改成从底部升起的全宽面板
    stage.classList.add('narrow');
    stage.style.width = '';
    stage.style.left = '';
    stage.style.top = '';
    stage.style.maxHeight = '';
    if (mask) mask.classList.remove('hidden');
  } else {
    stage.classList.remove('narrow');
    const r = anchor.getBoundingClientRect();
    const w = Math.min(360, window.innerWidth - 24);
    const h = Math.min(window.innerHeight - 84, 600);
    let left = r.left - w - 10;
    if (left < 8) left = Math.min(window.innerWidth - w - 8, r.right + 10);
    const top = Math.max(62, Math.min(r.top, window.innerHeight - h - 10));
    stage.style.width = w + 'px';
    stage.style.left = Math.max(8, left) + 'px';
    stage.style.top = top + 'px';
    stage.style.maxHeight = h + 'px';
    if (mask) mask.classList.add('hidden');
  }
  if (key) loadSubData(key);
}

function closeStage(keepHidden) {
  const stage = $('meStage');
  const body = $('meStageBody');
  if (!stage || !body) return;
  Array.from(body.children).forEach((page) => {
    const origin = stageOrigin.get(page.id);
    if (origin && origin.parent) origin.parent.insertBefore(page, origin.next || null);
    page.classList.add('hidden');
  });
  stageOrigin.clear();
  const mask = $('meStageMask');
  if (mask) mask.classList.add('hidden');
  if (!keepHidden) stage.classList.add('hidden');
}

if ($('meStageClose')) $('meStageClose').onclick = () => closeStage();
if ($('meStageMask')) $('meStageMask').onclick = () => closeStage();
document.addEventListener('click', (e) => {
  const st = $('meStage');
  if (!st || st.classList.contains('hidden')) return;
  if (st.contains(e.target)) return;
  if ($('meWrap') && $('meWrap').contains(e.target)) return;
  closeStage();
});

// 我的：头像卡填名字（账号接口里的邮箱/昵称）
async function loadMeCard() {
  try {
    const me = await api('/api/me');
    const u = me.user || me || {};
    const name = u.name || u.email || 'XBONE 用户';
    if ($('meName')) $('meName').textContent = name;
    if ($('meSub')) {
      const parts = [];
      if (u.email && u.email !== name) parts.push(u.email);
      if (u.plan_name) parts.push(u.plan_name);
      $('meSub').textContent = parts.join(' · ') || '已登录';
    }
  } catch (e) { /* 未登录由上层处理 */ }
}

const _origEnterApp = enterApp;
enterApp = async function () {
  await _origEnterApp();
  loadMeCard();
};

// ================= 侧边栏 =================
function openDrawer() { $('drawerMask').classList.remove('hidden'); }
function closeDrawer() { $('drawerMask').classList.add('hidden'); }
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') { closeDrawer(); $('noticeMask').classList.add('hidden'); }
});

// ================= 公告 =================
function openNotices() {
  $('noticeMask').classList.remove('hidden');
  $('noticeDot').classList.add('hidden'); // 打开后清除红点
  if (state.noticeStamp) localStorage.setItem('xbNoticeSeen', state.noticeStamp);
  const list = $('noticeList');
  if (list && !list.children.length && !list.dataset.loading) {
    list.dataset.loading = '1';
    loadNotices().finally(() => delete list.dataset.loading);
  }
}

// ================= 实时速率 =================
function fmtSpeed(bytes) {
  if (!bytes || bytes <= 0) return '0 B/s';
  return fmtBytes(bytes) + '/s';
}
async function loadSpeed() {
  try {
    const d = await api('/api/core/traffic');
    $('speedUp').textContent = fmtSpeed(d.up_bps);
    $('speedDown').textContent = fmtSpeed(d.down_bps);
    $('totalUp').textContent = fmtBytes(d.up_total || 0);
    $('totalDown').textContent = fmtBytes(d.down_total || 0);
  } catch { /* 内核未运行时静默 */ }
}
setInterval(loadSpeed, 2000);

// ================= 检查更新 =================
function relTime(v) {
  if (!v) return '-';
  const t = new Date(v);
  if (isNaN(t.getTime())) return '-';
  const p = (n) => String(n).padStart(2, '0');
  return `${t.getFullYear()}/${p(t.getMonth() + 1)}/${p(t.getDate())} ${p(t.getHours())}:${p(t.getMinutes())}`;
}
function renderUpdate(d) {
  const rows = [
    ['当前版本', d.current || 'dev'],
    ['最新版本', d.latest || '-'],
    ['设备架构', d.arch || '-'],
  ];
  $('updateInfo').innerHTML = rows.map(([k, v]) =>
    `<div class="item"><div class="k">${k}</div><div class="v">${v}</div></div>`).join('');
  const btn = $('applyUpdateBtn');
  const err = $('updateError');
  err.classList.add('hidden');
  if (d.has_update) {
    btn.classList.remove('hidden');
    btn.disabled = !d.apply_supported;
    btn.textContent = d.apply_supported ? '立即更新' : '请手动下载安装';
  } else {
    btn.classList.add('hidden');
  }
}
async function checkUpdate() {
  const btn = $('checkUpdateBtn');
  btn.disabled = true;
  btn.textContent = '检查中';
  try {
    const d = await api('/api/updates/check');
    renderUpdate(d);
  } catch (e) {
    $('updateError').textContent = e.message;
    $('updateError').classList.remove('hidden');
  } finally {
    btn.disabled = false;
    btn.textContent = '检查';
  }
}

function fmtMB(n) {
  if (!n || n <= 0) return '';
  return (n / 1048576).toFixed(1) + ' MB';
}
function setProg(phase, done, total, msg, pct) {
  const box = $('updateProg');
  if (!box) return;
  box.classList.remove('hidden');
  $('updateProgFill').style.width = (pct || 0) + '%';
  const size = total > 0 ? `${fmtMB(done)} / ${fmtMB(total)}` : fmtMB(done);
  $('updateProgMsg').textContent = msg + (size ? ' ' + size : '');
  $('updateProgPct').textContent = (pct || 0) + '%';
}
async function pollUpdateProgress(stopWhenDone) {
  let stall = 0;
  let lastDone = -1;
  while (true) {
    let d = null;
    try {
      d = await api('/api/updates/progress');
    } catch (e) {
      // 面板正在重启时会断开，说明已经在替换了
      setProg('install', 0, 0, '面板正在重启，稍等后会自动刷新…', 100);
      return;
    }
    if (!d) return;
    const phase = d.phase || '';
    if (phase === 'download') {
      setProg('download', d.done, d.total, '正在下载新版本', d.percent);
      stall = d.done === lastDone ? stall + 1 : 0;
      lastDone = d.done;
      if (stall >= 20 && d.total > 0) {
        $('updateProgMsg').textContent = '下载好像卡住了，可以关掉页面重试';
      }
    } else if (phase === 'install') {
      setProg('install', 0, 0, '下载完成，正在替换并重启面板…', 100);
      if (stopWhenDone) return;
    } else if (phase === 'error') {
      $('updateError').textContent = d.msg || '更新失败';
      $('updateError').classList.remove('hidden');
      return;
    }
    await new Promise((r) => setTimeout(r, 700));
  }
}

// 右上角「我的」：与安卓「我的」页对齐，点头像向左下展开，不再走抽屉
const SHOP_URL = 'https://xbone.fyi/shop';
const GB = 1073741824;

function humanSize(bytes) {
  const n = Number(bytes || 0);
  if (n >= 1024 * GB) return (n / 1024 / GB).toFixed(2) + ' TB';
  if (n >= GB) return (n / GB).toFixed(2) + ' GB';
  if (n >= 1048576) return (n / 1048576).toFixed(0) + ' MB';
  return n > 0 ? (n / 1024).toFixed(0) + ' KB' : '0 B';
}
function closeMe() { const p = $('mePop'); if (p) p.classList.add('hidden'); }

async function loadMePop() {
  try {
    const d = await api('/api/me');
    const u = d.user || {};
    const sub = d.subscription || {};
    $('meMail').textContent = u.email || u.username || '未命名账号';
    state.walletBalance = Number(u.balance || 0);
    $('meBalBig').textContent = '¥' + state.walletBalance.toFixed(2);
    const total = Number(sub.transfer_enable || 0);
    const used = Number(sub.transfer_used || 0);
    $('meLeft').textContent = humanSize(Math.max(0, total - used));
    $('meTotal').textContent = '/ ' + humanSize(total);
    const pct = total > 0 ? Math.min(100, Math.round(used * 100 / total)) : 0;
    $('meBar').style.width = Math.max(pct, 1) + '%';
    $('meExpire').textContent = sub.expired_at
      ? (sub.expired_at > Date.now() / 1000 ? '到期 ' + fmtTime(sub.expired_at * 1000) : '已过期')
      : '长期有效';
    $('meSession').textContent = '本次 ' + humanSize(sub.transfer_used || 0);
  } catch (e) {}
  try {
    const d = await api('/api/orders');
    const list = d.list || d.data || [];
    $('meOrdersSub').textContent = list.length
      ? `${list.length} 笔 · 最近 ${list[0].status_text || '处理中'}`
      : '还没有订单';
  } catch (e) {}
  try {
    const d = await api('/api/invite');
    const info = d.info || {};
    const codes = info.codes || [];
    const stat = info.stat || [];
    window.__inviteCode = (codes.find(c => c.status) || codes[0] || {}).code || '';
    const comm = Number(stat[4] || 0) / 100;
    $('meCommBig').textContent = '¥' + comm.toFixed(2);
    $('meInviteSub').textContent = `已邀请 ${stat[0] ?? 0} 人 · 可用佣金 ¥${comm.toFixed(2)}`;
  } catch (e) {}
  try {
    const v = await api('/api/panel/version');
    $('meUpdateSub').textContent = '当前版本 ' + String(v.version || 'dev').slice(0, 7);
  } catch (e) {}
  try {
    const sup = await api('/api/support');
    if (sup && sup.url) state.supportURL = sup.url;
  } catch (e) {}
}

if ($('meBtn')) {
  $('meBtn').onclick = (e) => {
    e.stopPropagation();
    const pop = $('mePop');
    const willShow = pop.classList.contains('hidden');
    pop.classList.toggle('hidden', !willShow);
    if (willShow) loadMePop();
  };
  document.addEventListener('click', (e) => {
    if ($('meWrap') && !$('meWrap').contains(e.target)) closeMe();
  });
  const go = (id, fn) => {
    const el = $(id);
    if (el) el.onclick = () => { closeMe(); fn(); };
  };
  const stageGo = (id, elemId, key, title) => {
    const el = $(id);
    if (!el) return;
    el.onclick = (ev) => {
      ev.stopPropagation();
      openStage(elemId, key, title, el);
    };
  };
  stageGo('meOrders', 'sub-orders', 'orders', '我的订单');
  stageGo('meShop', 'pane-shop', 'shop', '商城');
  stageGo('meUsage', 'sub-traffic', 'traffic', '流量明细');
  stageGo('meInvite', 'sub-invite', 'invite', '邀请返利');
  stageGo('meUpdate', 'sub-update', 'update', '检查更新');
  stageGo('meSettings', 'sub-settings', 'settings', '面板设置');

  const st = $('supportTicket');
  if (st) st.onclick = () => openSub('tickets');
  const so = $('supportOnline');
  if (so) so.onclick = () => {
    if (state.supportURL) { window.open(state.supportURL, '_blank'); return; }
    loadSupport().then(() => {
      if (state.supportURL) window.open(state.supportURL, '_blank');
      else alert('在线客服暂未开通，先提交工单吧');
    });
  };
}

// ---- 顶栏版本胶囊：静默检测 + 点击手动检测 + 有更新弹窗引导 ----
let verBusy = false;
async function refreshVersion(silent) {
  const chip = $('verChip');
  if (!chip || verBusy) return;
  verBusy = true;
  if (!silent) { chip.classList.remove('has-new'); chip.textContent = '检查中…'; }
  try {
    const d = await api('/api/updates/check');
    const cur = String(d.current || 'dev').slice(0, 7);
    const latest = String(d.latest || '').slice(0, 7);
    window.__hasUpdate = !!d.has_update && !!latest && latest !== cur;
    window.__latestVer = latest;
    window.__curVer = cur;
    chip.textContent = 'v' + cur;
    chip.classList.toggle('has-new', window.__hasUpdate);
    if (window.__hasUpdate) {
      const up = document.createElement('span');
      up.className = 'up';
      up.textContent = '↑';
      chip.appendChild(up);
      chip.title = '有新版本 ' + latest + '，点击更新';
    } else {
      chip.title = '已是最新版本，点击重新检测';
    }
  } catch (e) {
    chip.classList.remove('has-new');
    chip.textContent = 'v' + (window.__curVer || '—');
    chip.title = '检查更新失败：' + e.message;
  } finally {
    verBusy = false;
  }
}

async function applyUpdateNow() {
  openSub('update');
  const btn = $('applyUpdateBtn');
  if (btn) { btn.classList.remove('hidden'); btn.disabled = true; btn.textContent = '正在下载…'; }
  setProg('download', 0, 0, '正在下载新版本', 0);
  pollUpdateProgress(true);
  try {
    await api('/api/updates/apply', 'POST');
    if (btn) btn.textContent = '更新完成，正在重启…';
    setProg('install', 0, 0, '正在替换面板程序，约 5 秒后自动刷新…', 100);
    setTimeout(() => location.reload(), 8000);
  } catch (e) {
    $('updateError').textContent = e.message;
    $('updateError').classList.remove('hidden');
    if (btn) { btn.disabled = false; btn.textContent = '立即更新'; }
  }
}

if ($('verChip')) {
  $('verChip').onclick = async () => {
    closeMe();
    await refreshVersion(false);
    if (!window.__hasUpdate) {
      alert('当前已是最新版本 v' + (window.__curVer || '—'));
      return;
    }
    const ok = confirm(
      '发现新版本 ' + window.__latestVer + '（当前 v' + window.__curVer + '）\n\n' +
      '现在更新吗？更新会替换面板程序并重启，配置与登录状态保留。');
    if (ok) applyUpdateNow();
  };
}

if ($('checkUpdateBtn')) {
  $('checkUpdateBtn').onclick = checkUpdate;
  $('applyUpdateBtn').onclick = async () => {
    const btn = $('applyUpdateBtn');
    btn.disabled = true;
    btn.textContent = '正在下载…';
    setProg('download', 0, 0, '正在下载新版本', 0);
    pollUpdateProgress(true);
    try {
      await api('/api/updates/apply', 'POST');
      btn.textContent = '更新完成，正在重启…';
      setProg('install', 0, 0, '正在替换面板程序，约 5 秒后自动刷新…', 100);
      setTimeout(() => location.reload(), 8000);
    } catch (e) {
      $('updateError').textContent = e.message;
      $('updateError').classList.remove('hidden');
      btn.disabled = false;
      btn.textContent = '立即下载安装';
    }
  };
}
