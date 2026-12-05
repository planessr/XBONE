const $ = (id) => document.getElementById(id);
const TOKEN_KEY = 'xbone_token';
const PANEL_KEY = 'xbone_panel_token';

function token() { return localStorage.getItem(TOKEN_KEY) || ''; }
function panelToken() { return localStorage.getItem(PANEL_KEY) || ''; }

async function api(path, method = 'GET', body = null) {
  const opts = { method, headers: { 'Accept': 'application/json' } };
  if (body) { opts.headers['Content-Type'] = 'application/json'; opts.body = JSON.stringify(body); }
  if (token()) opts.headers['X-Token'] = token();
  if (panelToken()) opts.headers['X-Panel-Token'] = panelToken();
  const resp = await fetch(path, opts);
  const data = await resp.json().catch(() => ({}));
  if (!resp.ok) throw new Error(data.error || `HTTP ${resp.status}`);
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

function showView(which) {
  $('panelView').classList.toggle('hidden', which !== 'panel');
  $('loginView').classList.toggle('hidden', which !== 'login');
  $('homeView').classList.toggle('hidden', which !== 'home');
  $('logoutBtn').classList.toggle('hidden', which !== 'home');
}

async function loadMe() {
  const data = await api('/api/me');
  const u = data.user || {};
  const s = data.subscription || {};
  const plan = s.plan || {};
  const used = (s.u || 0) + (s.d || 0);
  $('userInfo').innerHTML = `
    <div class="item"><div class="k">邮箱</div><div class="v">${u.email || s.email || '-'}</div></div>
    <div class="item"><div class="k">套餐</div><div class="v">${plan.name || '-'}</div></div>
    <div class="item"><div class="k">到期时间</div><div class="v">${fmtTime(s.expired_at)}</div></div>
    <div class="item"><div class="k">已用流量</div><div class="v">${fmtBytes(used)} / ${fmtBytes(s.transfer_enable)}</div></div>`;
  $('subUrl').value = s.subscribe_url || '';
}

async function loadSubscription() {
  const data = await api('/api/subscription');
  $('subInfo').innerHTML = `
    <div class="item"><div class="k">加密订阅</div><div class="v">${data.encrypted ? '是' : '否'}</div></div>
    <div class="item"><div class="k">套餐信息头</div><div class="v">${data.user_info || '-'}</div></div>`;
  $('subPreview').textContent = data.content || '无内容';
}

async function loadCore() {
  const status = $('coreStatus');
  let procRunning = false, alive = false;
  try {
    const st = await api('/api/core/status');
    procRunning = !!st.process_running;
    alive = !!st.controller_alive;
    const errEl = $('coreError');
    if (st.last_error) { errEl.textContent = st.last_error; errEl.classList.remove('hidden'); }
    else { errEl.classList.add('hidden'); }
  } catch { /* 状态接口不可用时按未连接处理 */ }

  const proc = procRunning ? '进程运行中' : '进程未启动';
  if (alive) {
    status.textContent = `已连接 · ${proc}`;
    status.className = 'badge ok';
  } else {
    status.textContent = `未连接 · ${proc}`;
    status.className = 'badge bad';
  }

  try {
    await api('/api/core/version');
    const proxies = await api('/api/core/proxies');
    renderProxies(proxies.proxies || []);
  } catch (e) {
    if (!alive) $('proxies').innerHTML = `<p class="error">${e.message}</p>`;
  }
}

function renderProxies(proxies) {
  const groups = proxies.filter(p => p.all && p.all.length > 0);
  if (!groups.length) { $('proxies').innerHTML = '<p>暂无可切换分组</p>'; return; }
  $('proxies').innerHTML = groups.map(g => `
    <div class="proxy-group">
      <div class="g-head"><strong>${g.name}</strong><span class="muted">当前：${g.now || '-'}</span></div>
      <div class="proxy-list">
        ${g.all.map(name => `
          <button class="proxy-chip ${name === g.now ? 'active' : ''}" data-group="${g.name}" data-name="${name}">
            ${name}<span class="delay" data-delay="${name}"></span>
          </button>`).join('')}
      </div>
    </div>`).join('');

  document.querySelectorAll('.proxy-chip').forEach(chip => {
    chip.onclick = async () => {
      const group = chip.dataset.group, name = chip.dataset.name;
      try {
        await api('/api/core/proxies/switch', 'POST', { group, name });
        loadCore();
      } catch (e) { alert(e.message); }
    };
    chip.querySelector('.delay').onclick = async (ev) => {
      ev.stopPropagation();
      const name = chip.dataset.name;
      const el = chip.querySelector('.delay');
      el.textContent = ' 测试中…';
      try {
        const r = await api('/api/core/proxies/delay', 'POST', { name });
        el.textContent = ` ${r.delay}ms`;
      } catch (e) { el.textContent = ' 超时'; }
    };
  });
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
    if (!list.length) { $('trafficList').innerHTML = '<p class="empty">暂无流量记录</p>'; return; }
    const sorted = [...list].sort((a, b) => (b.record_at || 0) - (a.record_at || 0));
    $('trafficList').innerHTML = sorted.map(e => `
      <div class="list-item">
        <div class="item-head"><span class="item-title">${fmtTime(e.record_at)}</span><span class="item-meta">↑${fmtBytes(e.u)} ↓${fmtBytes(e.d)}</span></div>
      </div>`).join('');
  } catch (e) { $('trafficList').innerHTML = `<p class="error">${e.message}</p>`; }
}

async function loadNotices() {
  try {
    const data = await api('/api/notices');
    const list = (data.list || []).filter(n => n.show !== false);
    if (!list.length) { $('noticeList').innerHTML = '<p class="empty">暂无公告</p>'; return; }
    $('noticeList').innerHTML = list.map(n => `
      <div class="list-item">
        <div class="item-head"><span class="item-title">${escapeHtml(n.title)}</span><span class="item-meta">${fmtTime(n.updated_at || n.created_at)}</span></div>
        <div class="item-body">${escapeHtml(n.content)}</div>
      </div>`).join('');
  } catch (e) { $('noticeList').innerHTML = `<p class="error">${e.message}</p>`; }
}

async function loadTickets() {
  try {
    const data = await api('/api/tickets');
    const list = data.list || [];
    if (!list.length) { $('ticketList').innerHTML = '<p class="empty">暂无工单</p>'; return; }
    const levelText = ['低', '中', '高'];
    const statusText = ['处理中', '已关闭'];
    $('ticketList').innerHTML = list.map(t => `
      <div class="list-item">
        <div class="item-head"><span class="item-title">${escapeHtml(t.subject)}</span><span class="item-meta">${statusText[t.status] || '处理中'} · 优先级${levelText[t.level] || t.level}</span></div>
        ${t.message ? `<div class="item-body">${escapeHtml(t.message)}</div>` : ''}
        <div class="item-meta" style="margin-top:6px">${fmtTime(t.updated_at)}</div>
      </div>`).join('');
  } catch (e) { $('ticketList').innerHTML = `<p class="error">${e.message}</p>`; }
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

function loadBusiness() {
  loadTraffic(); loadNotices(); loadTickets(); loadKnowledge();
}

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
  $('loginError').classList.add('hidden');
  try {
    const data = await api('/api/login', 'POST', { email: $('email').value, password: $('password').value });
    localStorage.setItem(TOKEN_KEY, data.token);
    await loadMe(); await loadSubscription(); await loadCore(); loadBusiness();
    showView('home');
  } catch (err) {
    $('loginError').textContent = err.message;
    $('loginError').classList.remove('hidden');
  }
};

$('logoutBtn').onclick = () => {
  localStorage.removeItem(TOKEN_KEY);
  showView('login');
};

$('refreshSub').onclick = loadSubscription;
$('refreshTraffic').onclick = loadTraffic;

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
$('copySub').onclick = () => {
  $('subUrl').select();
  navigator.clipboard.writeText($('subUrl').value);
};
$('reloadCore').onclick = async () => {
  try {
    await api('/api/core/reload', 'POST');
    loadCore();
  } catch (e) { alert(e.message); }
};

async function enterApp() {
  if (token()) {
    try {
      await loadMe(); await loadSubscription(); await loadCore(); loadBusiness();
      showView('home');
    } catch {
      showView('login');
    }
  } else {
    showView('login');
  }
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
