<?php
/**
 * XBONE 更新发布页 · 独立单文件版
 *
 * 不依赖 Xboard、不依赖插件、不走 Laravel 路由。
 * 放到面板站点 public 目录（和 index.php 同级）即可访问：
 *   https://你的域名/xbone-admin.php
 *
 * 第一次打开会让你设置口令；之后凭口令进入。
 * 与插件共用同一份数据：storage/app/xbone-updates/
 */

declare(strict_types=1);
error_reporting(E_ALL);
ini_set('display_errors', '0');
@set_time_limit(0);
@ini_set('memory_limit', '256M');

// ---------------------------------------------------------------- 基础路径
$root = dirname(__DIR__);
$dataDir = $root . '/storage/app/xbone-updates';
if (!is_dir($dataDir)) {
    @mkdir($dataDir, 0755, true);
}
if (!is_dir($dataDir) || !is_writable($dataDir)) {
    $dataDir = __DIR__ . '/xbone-updates';
    @mkdir($dataDir, 0755, true);
}
$tokenFile = $dataDir . '/.admin_token';
$releasesFile = $dataDir . '/admin_releases.json';
$isHttps = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
    || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');
$self = strtok((string) ($_SERVER['REQUEST_URI'] ?? '/xbone-admin.php'), '?');

function h(?string $s): string
{
    return htmlspecialchars((string) $s, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

function loadReleases(string $file): array
{
    if (!is_file($file)) {
        return [];
    }
    $data = json_decode((string) @file_get_contents($file), true);
    $list = is_array($data) ? ($data['releases'] ?? []) : [];
    return is_array($list) ? $list : [];
}

function saveReleases(string $file, array $list): bool
{
    $json = json_encode(
        ['releases' => array_values($list)],
        JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRETTY_PRINT
    );
    if ($json === false) {
        return false;
    }
    $tmp = $file . '.tmp';
    if (@file_put_contents($tmp, $json, LOCK_EX) === false) {
        return false;
    }
    @chmod($tmp, 0640);
    return @rename($tmp, $file);
}

function httpGet(string $url, array $headers = [], int $timeout = 10): array
{
    if (!function_exists('curl_init')) {
        $ctx = stream_context_create(['http' => [
            'timeout' => $timeout,
            'header' => implode("\r\n", $headers),
            'ignore_errors' => true,
        ]]);
        $body = @file_get_contents($url, false, $ctx);
        $code = 0;
        if (isset($http_response_header[0])
            && preg_match('/\s(\d{3})\s/', $http_response_header[0], $m)) {
            $code = (int) $m[1];
        }
        return ['code' => $code, 'body' => $body === false ? '' : $body, 'err' => ''];
    }
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_FOLLOWLOCATION => true,
        CURLOPT_MAXREDIRS => 6,
        CURLOPT_CONNECTTIMEOUT => 4,
        CURLOPT_TIMEOUT => $timeout,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_HTTPHEADER => $headers,
        CURLOPT_USERAGENT => 'XBONE-Admin-Standalone',
    ]);
    $body = curl_exec($ch);
    $code = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
    $err = (string) curl_error($ch);
    curl_close($ch);
    return ['code' => $code, 'body' => $body === false ? '' : (string) $body, 'err' => $err];
}

function downloadTo(string $url, string $dest, int $timeout = 900): bool
{
    $fp = @fopen($dest, 'wb');
    if ($fp === false) {
        return false;
    }
    if (!function_exists('curl_init')) {
        $in = @fopen($url, 'rb');
        if ($in === false) {
            fclose($fp);
            return false;
        }
        stream_copy_to_stream($in, $fp);
        fclose($in);
        fclose($fp);
        return filesize($dest) > 0;
    }
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_FILE => $fp,
        CURLOPT_FOLLOWLOCATION => true,
        CURLOPT_MAXREDIRS => 8,
        CURLOPT_CONNECTTIMEOUT => 5,
        CURLOPT_TIMEOUT => $timeout,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_USERAGENT => 'XBONE-Admin-Standalone',
    ]);
    $ok = curl_exec($ch);
    $code = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
    curl_close($ch);
    fclose($fp);
    return $ok !== false && $code >= 200 && $code < 300 && filesize($dest) > 0;
}

function detectBuild(array $assets): string
{
    $best = '';
    $bestTs = -1;
    foreach ($assets as $a) {
        $name = (string) ($a['name'] ?? '');
        if (!preg_match('/^XBONE-([0-9a-fA-F]{7,40})-/i', $name, $m)) {
            continue;
        }
        $ts = strtotime((string) ($a['updated_at'] ?? $a['created_at'] ?? '')) ?: 0;
        if ($ts > $bestTs) {
            $bestTs = $ts;
            $best = strtolower($m[1]);
        }
    }
    return $best;
}

function normArch(string $arch): string
{
    $map = [
        'arm64-v8a' => 'arm64',
        'aarch64' => 'arm64',
        'x86_64' => 'amd64',
        'x64' => 'amd64',
        'armv7' => 'arm',
        'armv7l' => 'arm',
    ];
    $a = strtolower($arch);
    return $map[$a] ?? $a;
}

// ---------------------------------------------------------------- 口令
$token = is_file($tokenFile) ? trim((string) @file_get_contents($tokenFile)) : '';
$given = (string) ($_POST['p'] ?? $_GET['p'] ?? ($_COOKIE['xb_admin'] ?? ''));
$authed = $token !== '' && $given !== '' && hash_equals($token, $given);
if ($token === '') {
    if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['set_token'])) {
        $new = trim((string) ($_POST['set_token'] ?? ''));
        if (strlen($new) >= 8) {
            @file_put_contents($tokenFile, $new . "\n", LOCK_EX);
            @chmod($tokenFile, 0600);
            setcookie('xb_admin', $new, time() + 86400 * 30, '/', '', $isHttps, true);
            header('Location: ' . $self);
            exit;
        }
    }
}

$msg = '';
$notice = '';
if ($authed) {
    setcookie('xb_admin', $token, time() + 86400 * 30, '/', '', $isHttps, true);
}

// ---------------------------------------------------------------- 动作
if ($authed && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = (string) ($_POST['action'] ?? '');
    if ($action === 'save') {
        $version = trim((string) ($_POST['version'] ?? ''));
        if ($version === '') {
            $msg = '版本哈希不能为空';
        } else {
            $files = [];
            foreach ((array) ($_POST['files'] ?? []) as $k => $v) {
                $v = trim((string) $v);
                if ($v !== '') {
                    $files[(string) $k] = $v;
                }
            }
            $list = loadReleases($releasesFile);
            $kept = [];
            foreach ($list as $item) {
                if (is_array($item) && (string) ($item['version'] ?? '') !== $version) {
                    $kept[] = $item;
                }
            }
            array_unshift($kept, [
                'version' => $version,
                'published_at' => trim((string) ($_POST['published_at'] ?? '')) ?: gmdate('c'),
                'notes' => (string) ($_POST['notes'] ?? ''),
                'files' => $files,
            ]);
            $msg = saveReleases($releasesFile, array_slice($kept, 0, 50))
                ? '已保存，客户端下次检查即可看到 ' . $version
                : '保存失败：storage 目录没有写权限';
        }
    } elseif ($action === 'check') {
        $repo = trim((string) ($_POST['repo'] ?? 'planessr/XBONE')) ?: 'planessr/XBONE';
        $tag = trim((string) ($_POST['tag'] ?? 'latest')) ?: 'latest';
        $proxy = rtrim(trim((string) ($_POST['proxy'] ?? '')), '/');
        $ghToken = trim((string) ($_POST['gh_token'] ?? ''));
        $headers = ['Accept: application/vnd.github+json'];
        if ($ghToken !== '') {
            $headers[] = 'Authorization: Bearer ' . $ghToken;
        }
        $apiUrl = 'https://api.github.com/repos/' . $repo . '/releases/tags/' . rawurlencode($tag);
        $res = httpGet($apiUrl, $headers, 10);
        if ($res['code'] !== 200) {
            $notice = '读 GitHub 失败（HTTP ' . $res['code'] . '）'
                . ($res['err'] !== '' ? '：' . $res['err'] : '')
                . '。服务器可能出不了网，可在下面填加速前缀再试。';
        } else {
            $release = json_decode($res['body'], true);
            $assets = is_array($release['assets'] ?? null) ? $release['assets'] : [];
            $build = detectBuild($assets);
            if ($build === '') {
                $notice = 'Release 里没有形如 XBONE-<哈希>-<平台>-<架构> 的包';
            } else {
                $files = [];
                $done = 0;
                $fail = [];
                $dir = $dataDir;
                foreach ($assets as $a) {
                    $name = (string) ($a['name'] ?? '');
                    if (!preg_match(
                        '/^XBONE-([0-9a-fA-F]{7,40})-([a-z0-9]+)-([A-Za-z0-9._-]+?)\.'
                        . '(apk|exe|zip|deb|rpm|AppImage|dmg|ipk)$/',
                        $name,
                        $m
                    )) {
                        continue;
                    }
                    if (strtolower($m[1]) !== $build) {
                        continue;
                    }
                    $files[strtolower($m[2]) . '-' . normArch($m[3])] =
                        $self . '?p=' . rawurlencode($token) . '&file=' . rawurlencode($name);
                    $local = $dir . '/' . $name;
                    $size = (int) ($a['size'] ?? 0);
                    if (is_file($local) && ($size <= 0 || filesize($local) === $size)) {
                        $done++;
                        continue;
                    }
                    $url = (string) ($a['browser_download_url'] ?? '');
                    $ok = false;
                    if ($url !== '') {
                        $ok = downloadTo($url, $local . '.part');
                        if (!$ok && $proxy !== '') {
                            $ok = downloadTo($proxy . '/' . $url, $local . '.part');
                        }
                    }
                    if ($ok) {
                        @rename($local . '.part', $local);
                        $done++;
                    } else {
                        @unlink($local . '.part');
                        $fail[] = $name;
                    }
                }
                $notes = trim((string) ($release['body'] ?? ''));
                $list = loadReleases($releasesFile);
                $kept = [];
                foreach ($list as $item) {
                    if (is_array($item) && (string) ($item['version'] ?? '') !== $build) {
                        $kept[] = $item;
                    }
                }
                array_unshift($kept, [
                    'version' => $build,
                    'published_at' => (string) ($release['published_at'] ?? gmdate('c')),
                    'notes' => $notes,
                    'files' => $files,
                ]);
                saveReleases($releasesFile, array_slice($kept, 0, 50));
                $msg = '检测到 ' . $build . '，服务器已就绪 ' . $done . ' 个包'
                    . ($fail ? '，失败：' . implode(', ', $fail) : '');
            }
        }
    } elseif ($action === 'forget') {
        foreach (glob($dataDir . '/.cache-*.json') ?: [] as $f) {
            @unlink($f);
        }
        $msg = '清单缓存已清空';
    }
}

// 直接下载本地包
if ($authed && isset($_GET['file'])) {
    $name = basename((string) $_GET['file']);
    $path = $dataDir . '/' . $name;
    if (preg_match('/^XBONE-[0-9a-fA-F]{7,40}-/', $name) && is_file($path)) {
        while (ob_get_level() > 0) {
            @ob_end_clean();
        }
        header('Content-Type: application/octet-stream');
        header('Content-Disposition: attachment; filename="' . $name . '"');
        header('Content-Length: ' . filesize($path));
        readfile($path);
        exit;
    }
    http_response_code(404);
    exit('not found');
}

$releases = $authed ? loadReleases($releasesFile) : [];
$latest = $releases[0] ?? [];
$lFiles = is_array($latest['files'] ?? null) ? $latest['files'] : [];
$platforms = [
    'android-arm64' => 'Android arm64（apk）',
    'windows-amd64' => 'Windows amd64（exe/zip）',
    'macos-arm64' => 'macOS Apple 芯片（dmg）',
    'macos-amd64' => 'macOS Intel（dmg）',
    'linux-amd64' => 'Linux amd64（deb/AppImage）',
    'router' => '软路由面板',
];
?>
<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>XBONE 更新发布</title>
<style>
*{box-sizing:border-box}
body{margin:0;background:#080D20;color:#E8ECF8;
 font:14px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"PingFang SC",sans-serif}
.wrap{max-width:840px;margin:0 auto;padding:24px 16px 64px}
h1{font-size:20px;margin:0 0 4px}
.sub{color:#8E9AB8;font-size:12.5px;margin-bottom:18px}
.card{background:#1A1F36;border:1px solid rgba(255,255,255,.07);border-radius:16px;
 padding:16px;margin-bottom:14px}
.card h2{font-size:14px;margin:0 0 12px}
label{display:block;margin-bottom:10px}
label span{display:block;color:#8E9AB8;font-size:12px;margin-bottom:5px}
input,textarea{width:100%;background:rgba(255,255,255,.04);border:1px solid rgba(255,255,255,.08);
 border-radius:10px;color:#E8ECF8;padding:9px 11px;font:13px/1.5 inherit;outline:none}
textarea{min-height:96px;resize:vertical}
button{cursor:pointer;border:0;border-radius:10px;padding:10px 16px;font-size:13px;font-weight:600}
.primary{background:linear-gradient(90deg,#596DEB,#4A3FC8);color:#fff}
.ghost{background:rgba(255,255,255,.06);color:#E8ECF8;border:1px solid rgba(255,255,255,.08)}
.bar{display:flex;gap:10px;flex-wrap:wrap;margin-top:6px}
.ok{color:#7BE0A6}.bad{color:#FF9B9B}
.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace}
table{width:100%;border-collapse:collapse;font-size:12.5px}
td{border-top:1px solid rgba(255,255,255,.06);padding:8px 6px;vertical-align:top;color:#C6CDF0}
td.v{color:#F2C14E;font-weight:600;white-space:nowrap}
td.n{color:#8E9AB8}
.empty{color:#6C7896;text-align:center;padding:16px 0}
.foot{color:#6C7896;font-size:11.5px;margin-top:10px;word-break:break-all}
</style>
</head>
<body>
<div class="wrap">
<h1>XBONE 更新发布</h1>
<div class="sub">独立页面，不经过面板路由。数据和插件共用 storage/app/xbone-updates。</div>

<?php if (!$authed): ?>
  <?php if ($token === ''): ?>
  <form class="card" method="post">
    <h2>第一次使用：设置进入口令</h2>
    <label><span>口令（至少 8 位，只保存到服务器，不回显）</span>
      <input type="password" name="set_token" autofocus></label>
    <button class="primary" type="submit">保存口令并进入</button>
  </form>
  <?php else: ?>
  <form class="card" method="post">
    <h2>输入口令</h2>
    <?php if ($msg !== ''): ?><p class="bad"><?= h($msg) ?></p><?php endif; ?>
    <label><span>口令</span><input type="password" name="p" autofocus></label>
    <button class="primary" type="submit">进入</button>
  </form>
  <?php endif; ?>
<?php else: ?>

<?php if ($msg !== ''): ?><div class="card ok"><?= h($msg) ?></div><?php endif; ?>
<?php if ($notice !== ''): ?><div class="card bad"><?= h($notice) ?></div><?php endif; ?>

<form class="card" method="post">
  <h2>检测更新（从 GitHub 拉到本服务器）</h2>
  <input type="hidden" name="action" value="check">
  <label><span>GitHub 仓库</span><input name="repo" value="planessr/XBONE"></label>
  <label><span>Release 标签</span><input name="tag" value="latest"></label>
  <label><span>加速前缀（可选，如 https://gh-proxy.com/）</span><input name="proxy" placeholder="留空直连"></label>
  <label><span>GitHub Token（可选，仅用于读 API）</span><input name="gh_token" placeholder="ghp_..."></label>
  <div class="bar"><button class="primary" type="submit">开始检测并下载</button></div>
  <div class="foot">只在点这个按钮时才访问 GitHub；客户端只会访问你服务器上的包。</div>
</form>

<form class="card" method="post">
  <h2>手动发布一个版本</h2>
  <input type="hidden" name="action" value="save">
  <label><span>版本哈希</span>
    <input name="version" value="<?= h($latest['version'] ?? '') ?>" placeholder="a1b926b"></label>
  <label><span>发布时间</span>
    <input name="published_at" value="<?= h($latest['published_at'] ?? gmdate('c')) ?>"></label>
  <label><span>更新说明（一行一条）</span>
    <textarea name="notes"><?= h($latest['notes'] ?? '') ?></textarea></label>
  <?php foreach ($platforms as $key => $label): ?>
  <label><span><?= h($label) ?></span>
    <input name="files[<?= h($key) ?>]" value="<?= h($lFiles[$key] ?? '') ?>"></label>
  <?php endforeach; ?>
  <div class="bar">
    <button class="primary" type="submit">保存并下发</button>
    <button class="ghost" type="submit" name="action" value="forget">清空清单缓存</button>
  </div>
</form>

<div class="card">
  <h2>已发布的版本</h2>
  <table>
    <?php if (!$releases): ?>
      <tr><td class="empty">还没有发布记录</td></tr>
    <?php else: ?>
      <?php foreach ($releases as $r): ?>
      <tr>
        <td class="v"><?= h($r['version'] ?? '') ?></td>
        <td><?= h($r['published_at'] ?? '') ?></td>
        <td class="n"><?= nl2br(h($r['notes'] ?? '')) ?></td>
      </tr>
      <?php endforeach; ?>
    <?php endif; ?>
  </table>
</div>

<div class="card">
  <h2>环境自检</h2>
  <table>
    <tr><td>数据目录</td><td class="mono"><?= h($dataDir) ?></td></tr>
    <tr><td>可写</td><td><?= is_writable($dataDir) ? '是' : '<span class="bad">否</span>' ?></td></tr>
    <tr><td>PHP</td><td><?= h(PHP_VERSION) ?></td></tr>
    <tr><td>curl</td><td><?= function_exists('curl_init') ? '有' : '<span class="bad">没有</span>' ?></td></tr>
    <tr><td>已缓存包</td><td><?= count(glob($dataDir . '/XBONE-*') ?: []) ?> 个</td></tr>
  </table>
</div>

<?php endif; ?>
</div>
</body>
</html>
