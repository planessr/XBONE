<?php

namespace Plugin\XboneUpdate\Controllers;

use App\Http\Controllers\PluginController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;

/**
 * XBONE 客户端在线更新
 *
 * 版本号 = 提交短哈希（与客户端「版本与更新」页展示一致）。
 * 清单来源：GitHub Release 的产物文件名 XBONE-<hash>-<os>-<arch>.<ext>
 * 历史来源：仓库提交记录（每一条提交即一次构建）
 */
class UpdateController extends PluginController
{
    private const CACHE_KEY = 'xbone_update_manifest_v1';
    private const BACKUP_KEY = 'xbone_update_manifest_backup_v1';

    public function manifest(Request $request)
    {
        try {
            $data = $this->buildManifest();
            $data['force'] = $this->isForce(
                (string) $request->query('build', ''),
                $data
            );
            return $this->success($data);
        } catch (\Throwable $e) {
            $backup = Cache::get(self::BACKUP_KEY);
            if (is_array($backup)) {
                $backup['stale'] = true;
                return $this->success($backup);
            }
            return $this->fail('update source unavailable: ' . $e->getMessage());
        }
    }

    public function history()
    {
        try {
            $data = $this->buildManifest();
            return $this->success([
                'history' => $data['history'] ?? [],
                'latest' => $data['latest'] ?? null,
            ]);
        } catch (\Throwable $e) {
            return $this->fail($e->getMessage());
        }
    }

    /**
     * 下载：redirect 模式直接 302（可拼加速前缀），proxy 模式由服务器中转并透传 Range
     */
    public function download(Request $request, string $name)
    {
        if (!preg_match('/^XBONE-[0-9a-fA-F]{7,40}-[A-Za-z0-9._-]+$/i', $name)) {
            return response('bad name', 400);
        }
        $local = $this->mirrorDir() . '/' . $name;
        if (is_file($local)) {
            $this->sendFile($local, $name, $request);
            return response('', 500);
        }
        // 后台还没手动点过「检测更新」时，服务端补拉一次（客户端依旧只访问本服务器）
        try {
            $release = $this->fetchRelease();
        } catch (\Throwable $e) {
            return response('update source unavailable', 502);
        }
        $target = null;
        $size = 0;
        foreach (($release['assets'] ?? []) as $item) {
            if (($item['name'] ?? '') === $name) {
                $target = (string) ($item['browser_download_url'] ?? '');
                $size = (int) ($item['size'] ?? 0);
                break;
            }
        }
        if ($target === null || $target === '') {
            return response('asset not found', 404);
        }
        if (!$this->cacheAsset($name, $target, $size)) {
            return response('mirror failed', 502);
        }
        $this->sendFile($local, $name, $request);
        return response('', 500);
    }

    /**
     * mirror 模式：服务器把 GitHub 上的包拉一遍落到本地，之后所有客户端都从服务器下。
     * 支持断点续传、并发去重（flock）、大小校验。
     */
    private function mirror(string $name, string $target, int $expectedSize, Request $request): void
    {
        $dir = trim((string) $this->getConfig('mirror_dir', ''));
        if ($dir === '') {
            $dir = storage_path('app/xbone-updates');
        }
        if (!is_dir($dir)) {
            @mkdir($dir, 0755, true);
        }
        $file = rtrim($dir, '/') . '/' . $name;

        $needFetch = !is_file($file);
        if (!$needFetch && $expectedSize > 0 && filesize($file) !== $expectedSize) {
            $needFetch = true;
        }
        if ($needFetch) {
            $lockPath = $file . '.lock';
            $lock = @fopen($lockPath, 'c');
            if ($lock === false || !flock($lock, LOCK_EX)) {
                if ($lock) {
                    fclose($lock);
                }
                http_response_code(503);
                header('Retry-After: 5');
                echo 'mirror busy';
                exit;
            }
            try {
                $stillNeed = !is_file($file) ||
                    ($expectedSize > 0 && filesize($file) !== $expectedSize);
                if ($stillNeed) {
                    $tmp = $file . '.part';
                    if (!$this->downloadTo($target, $tmp)) {
                        @unlink($tmp);
                        flock($lock, LOCK_UN);
                        fclose($lock);
                        http_response_code(502);
                        echo 'mirror download failed';
                        exit;
                    }
                    @rename($tmp, $file);
                }
            } catch (\Throwable $e) {
                @unlink($file . '.part');
                flock($lock, LOCK_UN);
                fclose($lock);
                http_response_code(502);
                echo 'mirror error: ' . $e->getMessage();
                exit;
            }
            flock($lock, LOCK_UN);
            fclose($lock);
        }

        if (!is_file($file)) {
            http_response_code(502);
            echo 'mirror missing';
            exit;
        }
        $this->sendFile($file, $name, $request);
    }

    /** 把一个包缓存到本地，已存在且大小一致就跳过 */
    private function cacheAsset(string $name, string $url, int $expectedSize): bool
    {
        $local = $this->mirrorDir() . '/' . $name;
        if (is_file($local) && ($expectedSize <= 0 || filesize($local) === $expectedSize)) {
            return true;
        }
        $lock = @fopen($local . '.lock', 'c');
        if ($lock !== false && flock($lock, LOCK_EX)) {
            try {
                if (!is_file($local) ||
                    ($expectedSize > 0 && filesize($local) !== $expectedSize)) {
                    $tmp = $local . '.part';
                    if ($this->downloadTo($url, $tmp)) {
                        @rename($tmp, $local);
                    } else {
                        @unlink($tmp);
                    }
                }
            } finally {
                flock($lock, LOCK_UN);
                fclose($lock);
            }
        } elseif ($lock !== false) {
            fclose($lock);
        }
        return is_file($local) &&
            ($expectedSize <= 0 || filesize($local) === $expectedSize);
    }

    private function downloadTo(string $url, string $dest): bool
    {
        $fp = @fopen($dest, 'wb');
        if ($fp === false) {
            return false;
        }
        $prefix = trim((string) $this->getConfig('proxy_prefix', ''));
        $sources = [$url];
        if ($prefix !== '') {
            $sources[] = rtrim($prefix, '/') . '/' . $url;
        }
        foreach ($sources as $src) {
            $ch = curl_init($src);
            curl_setopt_array($ch, [
                CURLOPT_FILE => $fp,
                CURLOPT_FOLLOWLOCATION => true,
                CURLOPT_MAXREDIRS => 8,
                CURLOPT_TIMEOUT => 1800,
                CURLOPT_USERAGENT => 'XBONE-Update-Plugin',
            ]);
            $ok = curl_exec($ch);
            $code = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
            curl_close($ch);
            if ($ok !== false && $code >= 200 && $code < 300) {
                fclose($fp);
                return true;
            }
            ftruncate($fp, 0);
            rewind($fp);
        }
        fclose($fp);
        return false;
    }

    /** 带 Range 的文件输出（自己实现，避免依赖框架版本的 sendfile 行为） */
    private function sendFile(string $path, string $name, Request $request): void
    {
        $size = (int) filesize($path);
        $start = 0;
        $end = $size > 0 ? $size - 1 : 0;
        $code = 200;
        $range = (string) $request->header('Range', '');
        if ($range !== '' && preg_match('/bytes=(\d*)-(\d*)/', $range, $m)) {
            if ($m[1] !== '') {
                $start = (int) $m[1];
            }
            if ($m[2] !== '') {
                $end = (int) $m[2];
            }
            if ($end >= $size) {
                $end = $size - 1;
            }
            if ($start > $end) {
                http_response_code(416);
                header('Content-Range: bytes */' . $size);
                exit;
            }
            $code = 206;
        }

        $length = $end - $start + 1;
        while (ob_get_level() > 0) {
            @ob_end_clean();
        }
        http_response_code($code);
        header('Content-Type: application/vnd.android.package-archive');
        header('Content-Disposition: attachment; filename="' . $name . '"');
        header('Accept-Ranges: bytes');
        header('Content-Length: ' . $length);
        header('X-Accel-Buffering: no');
        if ($code === 206) {
            header('Content-Range: bytes ' . $start . '-' . $end . '/' . $size);
        }

        $fp = @fopen($path, 'rb');
        if ($fp === false) {
            exit;
        }
        fseek($fp, $start);
        $left = $length;
        while ($left > 0 && !feof($fp)) {
            $chunk = fread($fp, min(262144, $left));
            if ($chunk === false || $chunk === '') {
                break;
            }
            echo $chunk;
            $left -= strlen($chunk);
            flush();
        }
        fclose($fp);
        exit;
    }

    // ------------------------------------------------------------------
    // 后台在线发布：手动填哈希 / 更新说明 / 各平台安装包地址
    // ------------------------------------------------------------------

    private function mirrorDir(): string
    {
        $dir = trim((string) $this->getConfig('mirror_dir', ''));
        if ($dir === '') {
            $dir = storage_path('app/xbone-updates');
        }
        if (!is_dir($dir)) {
            @mkdir($dir, 0755, true);
        }
        return rtrim($dir, '/');
    }

    private function adminReleasesPath(): string
    {
        return $this->mirrorDir() . '/admin_releases.json';
    }

    private function loadAdminReleases(): array
    {
        $path = $this->adminReleasesPath();
        if (!is_file($path)) {
            return [];
        }
        $raw = @file_get_contents($path);
        if ($raw === false || $raw === '') {
            return [];
        }
        $data = json_decode($raw, true);
        if (!is_array($data)) {
            return [];
        }
        $list = $data['releases'] ?? [];
        return is_array($list) ? $list : [];
    }

    private function saveAdminReleases(array $releases): bool
    {
        $path = $this->adminReleasesPath();
        $json = json_encode(
            ['releases' => array_values($releases)],
            JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRETTY_PRINT
        );
        if ($json === false) {
            return false;
        }
        $tmp = $path . '.tmp';
        if (@file_put_contents($tmp, $json) === false) {
            return false;
        }
        @chmod($tmp, 0640);
        return @rename($tmp, $path);
    }

    /** 架构别名归一，保证客户端能精确命中 os-arch */
    private function normArch(string $arch): string
    {
        $a = strtolower($arch);
        $map = [
            'arm64-v8a' => 'arm64',
            'aarch64' => 'arm64',
            'x86_64' => 'amd64',
            'x64' => 'amd64',
            'armv7' => 'arm',
            'armv7l' => 'arm',
            'arm' => 'arm',
        ];
        return $map[$a] ?? $a;
    }

    private function mergeAdminReleases(array $base, array $ghDownloads): array
    {
        $admin = $this->loadAdminReleases();
        if (empty($admin)) {
            return $base;
        }
        $history = [];
        $seen = [];
        foreach ($admin as $item) {
            if (!is_array($item)) {
                continue;
            }
            $version = trim((string) ($item['version'] ?? ''));
            if ($version === '' || isset($seen[$version])) {
                continue;
            }
            $seen[$version] = true;
            $files = [];
            if (isset($item['files']) && is_array($item['files'])) {
                foreach ($item['files'] as $k => $v) {
                    $v = trim((string) $v);
                    if ($v !== '') {
                        $files[(string) $k] = $v;
                    }
                }
            }
            $entry = [
                'version' => $version,
                'build' => $version,
                'published_at' => (string) ($item['published_at'] ?? ''),
                'notes' => (string) ($item['notes'] ?? ''),
                'size' => isset($item['size']) ? (int) $item['size'] : null,
                'sha256' => isset($item['sha256']) ? (string) $item['sha256'] : null,
                'downloads' => $files,
                'manual' => true,
            ];
            $history[] = $entry;
        }
        foreach (($base['history'] ?? []) as $item) {
            $version = (string) ($item['version'] ?? '');
            if ($version === '' || isset($seen[$version])) {
                continue;
            }
            $seen[$version] = true;
            $history[] = $item;
        }
        if (empty($history)) {
            return $base;
        }
        // 手工记录排最前（发布即生效），其余按原顺序
        $latest = $history[0];
        if (empty($latest['downloads'])) {
            $latest['downloads'] = $ghDownloads;
        }
        $base['latest'] = $latest;
        $base['history'] = $history;
        if (!empty($latest['downloads']['android-arm64'])) {
            $base['download_url'] = $latest['downloads']['android-arm64'];
        }
        return $base;
    }

    private function adminAuthorized(Request $request): bool
    {
        $token = trim((string) $this->getConfig('admin_token', ''));
        if ($token === '') {
            return false;
        }
        $given = (string) $request->query('token', '');
        if ($given === '') {
            $given = (string) $request->header('X-Admin-Token', '');
        }
        return $given !== '' && hash_equals($token, $given);
    }

    /** 后台页面：填哈希 + 更新说明 + 各平台包地址 */
    public function admin(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response(
                'XboneUpdate 后台未授权：请在插件配置里填写 admin_token，然后访问 ?token=你的token',
                403
            );
        }
        $token = (string) $request->query('token', '');
        $releases = $this->loadAdminReleases();
        $latest = $releases[0] ?? [];
        $files = is_array($latest['files'] ?? null) ? $latest['files'] : [];
        $rows = '';
        foreach ($releases as $item) {
            $v = htmlspecialchars((string) ($item['version'] ?? ''), ENT_QUOTES);
            $d = htmlspecialchars((string) ($item['published_at'] ?? ''), ENT_QUOTES);
            $n = htmlspecialchars((string) ($item['notes'] ?? ''), ENT_QUOTES);
            $rows .= '<tr><td class="v">' . $v . '</td><td>' . $d
                . '</td><td class="notes">' . nl2br($n) . '</td></tr>';
        }
        if ($rows === '') {
            $rows = '<tr><td colspan="3" class="empty">还没有手工发布的版本</td></tr>';
        }
        $platforms = [
            'android-arm64' => 'Android arm64 (apk)',
            'windows-amd64' => 'Windows amd64 (exe/zip)',
            'macos-arm64' => 'macOS Apple 芯片 (dmg)',
            'macos-amd64' => 'macOS Intel (dmg)',
            'linux-amd64' => 'Linux amd64 (deb/AppImage)',
            'router' => '软路由面板',
        ];
        $inputs = '';
        foreach ($platforms as $key => $label) {
            $val = htmlspecialchars((string) ($files[$key] ?? ''), ENT_QUOTES);
            $inputs .= '<label class="field"><span>' . $label . '</span>'
                . '<input name="files[' . $key . ']" value="' . $val . '"'
                . ' placeholder="留空则自动用 GitHub 对应的包"></label>';
        }
        $version = htmlspecialchars((string) ($latest['version'] ?? ''), ENT_QUOTES);
        $notes = htmlspecialchars((string) ($latest['notes'] ?? ''), ENT_QUOTES);
        $published = htmlspecialchars(
            (string) ($latest['published_at'] ?? gmdate('c')),
            ENT_QUOTES
        );
        $tokenHtml = htmlspecialchars($token, ENT_QUOTES);

        $html = '<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">'
            . '<meta name="viewport" content="width=device-width,initial-scale=1">'
            . '<title>XBONE 更新发布</title><style>'
            . 'body{margin:0;background:#080D20;color:#E8ECF8;font:14px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif}'
            . '.wrap{max-width:820px;margin:0 auto;padding:28px 18px 60px}'
            . 'h1{font-size:20px;margin:0 0 4px}.sub{color:#8E9AB8;font-size:12.5px;margin-bottom:20px}'
            . '.card{background:#1A1F36;border:1px solid rgba(255,255,255,.07);border-radius:16px;padding:16px;margin-bottom:16px}'
            . '.card h2{font-size:14px;margin:0 0 12px;color:#E8ECF8}'
            . 'label.field{display:block;margin-bottom:10px}'
            . 'label.field span{display:block;color:#8E9AB8;font-size:12px;margin-bottom:5px}'
            . 'input,textarea{width:100%;box-sizing:border-box;background:rgba(255,255,255,.04);border:1px solid rgba(255,255,255,.08);'
            . 'border-radius:10px;color:#E8ECF8;padding:9px 11px;font:13px/1.5 inherit;outline:none}'
            . 'textarea{min-height:110px;resize:vertical}'
            . 'button{cursor:pointer;border:0;border-radius:10px;padding:10px 16px;font-size:13px;font-weight:600}'
            . '.primary{background:linear-gradient(90deg,#596DEB,#4A3FC8);color:#fff}'
            . '.ghost{background:rgba(255,255,255,.06);color:#E8ECF8;border:1px solid rgba(255,255,255,.08)}'
            . 'table{width:100%;border-collapse:collapse;font-size:12.5px}'
            . 'td{border-top:1px solid rgba(255,255,255,.06);padding:8px 6px;vertical-align:top;color:#C6CDF0}'
            . 'td.v{color:#F2C14E;font-weight:600;white-space:nowrap}td.notes{color:#8E9AB8}'
            . '.empty{color:#6C7896;text-align:center;padding:18px 0}'
            . '.bar{display:flex;gap:10px;flex-wrap:wrap;margin-top:12px}'
            . '.tip{color:#6C7896;font-size:11.5px;margin-top:8px}'
            . '</style></head><body><div class="wrap">'
            . '<h1>XBONE 更新发布</h1>'
            . '<div class="sub">填写哈希与更新说明即可让所有客户端收到更新；安装包地址留空会自动取 GitHub 上的同名包。</div>'
            . '<form class="card" method="post" action="/api/v1/xbone/update/admin/save?token=' . $tokenHtml . '">'
            . '<h2>发布一个版本</h2>'
            . '<label class="field"><span>版本哈希（7 位提交短哈希）</span>'
            . '<input name="version" value="' . $version . '" placeholder="a033522"></label>'
            . '<label class="field"><span>发布时间</span>'
            . '<input name="published_at" value="' . $published . '" placeholder="2026-12-19T14:00:00Z"></label>'
            . '<label class="field"><span>更新说明（一行一条，客户端按行展示）</span>'
            . '<textarea name="notes" placeholder="修复首页延迟不跟随测速&#10;新增版本与更新页面">' . $notes . '</textarea></label>'
            . $inputs
            . '<div class="bar">'
            . '<button class="primary" type="submit">保存并下发</button>'
            . '<button class="ghost" type="button" onclick="check()">检测更新（下载到服务器）</button>'
            . '<button class="ghost" type="button" onclick="meta()">只取版本信息（不下载）</button>'
            . '</div>'
            . '<div class="tip" id="tip"></div>'
            . '</form>'
            . '<div class="card"><h2>已发布的版本</h2><table>' . $rows . '</table></div>'
            . '</div><script>'
            . 'const token=' . json_encode($token) . ';'
            . 'function tip(t){document.getElementById("tip").textContent=t}'
            . 'function fill(l){if(!l)return;'
            . 'if(l.version){document.querySelector("[name=version]").value=l.version;'
            . 'document.querySelector("[name=published_at]").value=l.published_at||"";'
            . 'document.querySelector("[name=notes]").value=l.notes||"";}'
            . 'const files=(l.downloads||{});for(const k in files){'
            . 'const el=document.querySelector("[name=\'files["+k+"]\']");if(el){el.value=files[k];}}}'
            . 'async function meta(){tip("正在检测 GitHub…");'
            . 'try{const r=await fetch("/api/v1/xbone/update/admin/sync?token="+encodeURIComponent(token));'
            . 'const j=await r.json();const d=j.data||{};fill(d.latest);'
            . 'tip("检测到最新构建 "+((d.latest&&d.latest.version)||"（无）"));}catch(e){tip("检测失败: "+e)}}'
            . 'async function check(){tip("正在检测并下载包到服务器，大文件可能要一两分钟…");'
            . 'try{const r=await fetch("/api/v1/xbone/update/admin/check?token="+encodeURIComponent(token),{method:"POST"});'
            . 'const j=await r.json();const d=j.data||{};'
            . 'if(j.code!==200){tip("检测失败: "+(j.message||""));return}'
            . 'fill({version:d.build,published_at:d.published_at,notes:d.notes,downloads:d.files});'
            . 'tip("已检测到 "+d.build+"，服务器已缓存 "+((d.mirrored||[]).length)+" 个包"'
            . '+(((d.failed||[]).length)?"，失败: "+d.failed.join(", "):"")+"\\n目录: "+(d.dir||""));'
            . '}catch(e){tip("检测失败: "+e)}}'
            . '</script></body></html>';

        return response($html, 200)->header('Content-Type', 'text/html; charset=utf-8');
    }

    public function adminSave(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response('forbidden', 403);
        }
        $version = trim((string) $request->input('version', ''));
        if ($version === '') {
            return response('version required', 422);
        }
        $notes = (string) $request->input('notes', '');
        $published = trim((string) $request->input('published_at', ''));
        if ($published === '') {
            $published = gmdate('c');
        }
        $files = [];
        $rawFiles = $request->input('files', []);
        if (is_array($rawFiles)) {
            foreach ($rawFiles as $k => $v) {
                $v = trim((string) $v);
                if ($v !== '') {
                    $files[(string) $k] = $v;
                }
            }
        }
        $releases = $this->loadAdminReleases();
        $kept = [];
        foreach ($releases as $item) {
            if (is_array($item) && (string) ($item['version'] ?? '') !== $version) {
                $kept[] = $item;
            }
        }
        array_unshift($kept, [
            'version' => $version,
            'published_at' => $published,
            'notes' => $notes,
            'files' => $files,
        ]);
        if (count($kept) > 50) {
            $kept = array_slice($kept, 0, 50);
        }
        $ok = $this->saveAdminReleases($kept);
        Cache::forget(self::CACHE_KEY);
        $token = (string) $request->query('token', '');
        if (!$ok) {
            return response('保存失败，检查 storage 目录权限', 500);
        }
        return redirect('/api/v1/xbone/update/admin?token=' . rawurlencode($token));
    }

    public function adminSync(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response()->json(['code' => 403, 'message' => 'forbidden']);
        }
        try {
            Cache::forget(self::CACHE_KEY);
            $data = $this->compose();
            return response()->json(['code' => 200, 'data' => $data]);
        } catch (\Throwable $e) {
            return response()->json(['code' => 500, 'message' => $e->getMessage()]);
        }
    }

    /**
     * 后台「检测更新」：手动点一下才执行
     * 1. 拉 GitHub 最新 Release，取出最新构建（文件名里的哈希）
     * 2. 把该构建的包下载到本服务器
     * 3. 自动写一条发布记录（哈希 + 更新说明 + 本地下载地址）
     */
    public function adminCheck(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response()->json(['code' => 403, 'message' => 'forbidden', 'data' => null]);
        }
        try {
            Cache::forget(self::CACHE_KEY);
            $release = $this->fetchRelease();
            $build = '';
            $files = [];
            $mirrored = [];
            $failed = [];
            foreach (($release['assets'] ?? []) as $asset) {
                $name = (string) ($asset['name'] ?? '');
                if (!preg_match(
                    '/^XBONE-([0-9a-fA-F]{7,40})-([a-z0-9]+)-([A-Za-z0-9._-]+?)\.'
                    . '(apk|exe|zip|deb|rpm|AppImage|dmg|ipk)$/',
                    $name,
                    $m
                )) {
                    continue;
                }
                $hash = strtolower($m[1]);
                if ($build === '') {
                    $build = $hash;
                }
                if ($hash !== $build) {
                    continue;
                }
                $url = (string) ($asset['browser_download_url'] ?? '');
                if ($url === '') {
                    continue;
                }
                if ($this->cacheAsset($name, $url, (int) ($asset['size'] ?? 0))) {
                    $mirrored[] = $name;
                } else {
                    $failed[] = $name;
                }
                $files[strtolower($m[2]) . '-' . $this->normArch($m[3])] =
                    url('/api/v1/xbone/update/download/' . rawurlencode($name));
            }
            if ($build === '') {
                return response()->json([
                    'code' => 404,
                    'message' => 'Release 里没有形如 XBONE-<hash>-<os>-<arch> 的包',
                    'data' => null,
                ]);
            }

            $notes = '';
            foreach ($this->safeCommits() as $item) {
                $sha = strtolower(substr((string) ($item['sha'] ?? ''), 0, 7));
                if ($sha === $build) {
                    $notes = trim(explode("\n", (string) ($item['commit']['message'] ?? ''))[0]);
                    break;
                }
            }
            if ($notes === '') {
                $notes = trim((string) ($release['body'] ?? ''));
            }
            $publishedAt = (string) ($release['published_at'] ?? '');
            if ($publishedAt === '') {
                $publishedAt = gmdate('c');
            }

            $kept = [];
            foreach ($this->loadAdminReleases() as $item) {
                if (!is_array($item)) {
                    continue;
                }
                if ((string) ($item['version'] ?? '') === $build) {
                    if (empty($files) && !empty($item['files'])) {
                        $files = $item['files'];
                    }
                    continue;
                }
                $kept[] = $item;
            }
            array_unshift($kept, [
                'version' => $build,
                'published_at' => $publishedAt,
                'notes' => $notes,
                'files' => $files,
            ]);
            $this->saveAdminReleases(array_slice($kept, 0, 50));
            Cache::forget(self::CACHE_KEY);

            return response()->json([
                'code' => 200,
                'data' => [
                    'build' => $build,
                    'notes' => $notes,
                    'published_at' => $publishedAt,
                    'files' => $files,
                    'mirrored' => $mirrored,
                    'failed' => $failed,
                    'dir' => $this->mirrorDir(),
                ],
            ]);
        } catch (\Throwable $e) {
            return response()->json(['code' => 500, 'message' => $e->getMessage(), 'data' => null]);
        }
    }

    public function adminMirror(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response()->json(['code' => 403, 'message' => 'forbidden']);
        }
        $done = [];
        $failed = [];
        try {
            $release = $this->fetchRelease();
            foreach (($release['assets'] ?? []) as $asset) {
                $name = (string) ($asset['name'] ?? '');
                if (!str_starts_with($name, 'XBONE-')) {
                    continue;
                }
                $url = (string) ($asset['browser_download_url'] ?? '');
                if ($url === '') {
                    continue;
                }
                $dest = $this->mirrorDir() . '/' . $name;
                if (is_file($dest) && filesize($dest) === (int) ($asset['size'] ?? 0)) {
                    $done[] = $name;
                    continue;
                }
                if ($this->downloadTo($url, $dest . '.part')) {
                    @rename($dest . '.part', $dest);
                    $done[] = $name;
                } else {
                    @unlink($dest . '.part');
                    $failed[] = $name;
                }
            }
        } catch (\Throwable $e) {
            return response()->json(['code' => 500, 'message' => $e->getMessage()]);
        }
        return response()->json([
            'code' => 200,
            'data' => ['mirrored' => $done, 'failed' => $failed, 'dir' => $this->mirrorDir()],
        ]);
    }

    private function isForce(string $current, array $manifest): bool
    {
        $min = trim((string) $this->getConfig('min_supported', ''));
        if ($min === '' || $current === '') {
            return false;
        }
        if ($current === $min) {
            return false;
        }
        $order = [];
        foreach (($manifest['history'] ?? []) as $item) {
            $order[] = (string) ($item['version'] ?? '');
        }
        $minIndex = array_search($min, $order, true);
        $curIndex = array_search($current, $order, true);
        if ($minIndex === false) {
            return false;
        }
        if ($curIndex === false) {
            return true;
        }
        return $curIndex > $minIndex;
    }

    private function buildManifest(): array
    {
        $ttl = (int) $this->getConfig('cache_ttl', 300);
        $ttl = $ttl > 0 ? $ttl : 300;
        $data = Cache::remember(self::CACHE_KEY, $ttl, function () {
            return $this->compose();
        });
        Cache::put(self::BACKUP_KEY, $data, 86400);
        return $data;
    }

    private function compose(): array
    {
        $release = $this->fetchRelease();
        $commit = $this->safeCommits();

        $assetsByBuild = [];
        $downloads = [];
        $sizes = [];
        $digests = [];
        foreach (($release['assets'] ?? []) as $asset) {
            $name = (string) ($asset['name'] ?? '');
            if (!preg_match(
                '/^XBONE-([0-9a-fA-F]{7,40})-([a-z0-9]+)-([A-Za-z0-9._-]+?)\.(apk|exe|zip|deb|rpm|AppImage|dmg|ipk)$/',
                $name,
                $m
            )) {
                continue;
            }
            $build = strtolower($m[1]);
            $platform = strtolower($m[2]);
            $arch = strtolower($m[3]);
            $assetsByBuild[$build][] = $name;
            $downloads[$platform . '-' . $this->normArch($arch)] = url(
                '/api/v1/xbone/update/download/' . rawurlencode($name)
            );
            $sizes[$build] = max($sizes[$build] ?? 0, (int) ($asset['size'] ?? 0));
            $digest = (string) ($asset['digest'] ?? '');
            if (str_starts_with($digest, 'sha256:')) {
                $digests[$build] = substr($digest, 7);
            }
        }

        $latestBuild = '';
        if (!empty($assetsByBuild)) {
            $latestBuild = (string) array_key_first($assetsByBuild);
        }

        $notesMap = $this->getConfig('notes_map', []);
        if (!is_array($notesMap)) {
            $notesMap = [];
        }

        $history = [];
        $seen = [];
        foreach ($commit as $item) {
            $sha = strtolower(substr((string) ($item['sha'] ?? ''), 0, 7));
            if ($sha === '' || isset($seen[$sha])) {
                continue;
            }
            $seen[$sha] = true;
            $message = trim((string) ($item['commit']['message'] ?? ''));
            $firstLine = trim(explode("\n", $message)[0] ?? '');
            $notes = (string) ($notesMap[$sha] ?? $firstLine);
            $date = (string) ($item['commit']['author']['date']
                ?? $item['commit']['committer']['date']
                ?? '');
            $entry = [
                'version' => $sha,
                'build' => $sha,
                'published_at' => $date,
                'notes' => $notes,
                'size' => $sizes[$sha] ?? null,
                'sha256' => $digests[$sha] ?? null,
            ];
            if ($sha === $latestBuild) {
                $entry['downloads'] = $downloads;
                $entry['is_latest'] = true;
            }
            $history[] = $entry;
        }

        // Release 里的构建若不在提交列表（比如浅克隆），补一条
        if ($latestBuild !== '' && !isset($seen[$latestBuild])) {
            array_unshift($history, [
                'version' => $latestBuild,
                'build' => $latestBuild,
                'published_at' => (string) ($release['published_at'] ?? ''),
                'notes' => trim((string) ($release['body'] ?? '')),
                'size' => $sizes[$latestBuild] ?? null,
                'sha256' => $digests[$latestBuild] ?? null,
                'downloads' => $downloads,
                'is_latest' => true,
            ]);
        }

        $latest = $history[0] ?? null;
        if ($latest !== null) {
            $latest['downloads'] = $downloads;
        }

        $result = [
            'latest' => $latest,
            'history' => $history,
            'assets' => $assetsByBuild,
            'download_url' => $downloads['android-arm64'] ?? null,
        ];

        return $this->mergeAdminReleases($result, $downloads);
    }

    private function fetchRelease(): array
    {
        $repo = (string) $this->getConfig('repo', 'planessr/XBONE');
        $tag = (string) $this->getConfig('release_tag', 'latest');
        return $this->github('/repos/' . $repo . '/releases/tags/' . rawurlencode($tag));
    }

    private function safeCommits(): array
    {
        try {
            $repo = (string) $this->getConfig('repo', 'planessr/XBONE');
            $list = $this->github('/repos/' . $repo . '/commits?per_page=30');
            return is_array($list) ? $list : [];
        } catch (\Throwable $e) {
            return [];
        }
    }

    private function github(string $path): array
    {
        $url = 'https://api.github.com' . $path;
        $headers = [
            'Accept: application/vnd.github+json',
            'X-GitHub-Api-Version: 2022-11-28',
            'User-Agent: XBONE-Update-Plugin',
        ];
        $token = (string) $this->getConfig('github_token', '');
        if ($token !== '') {
            $headers[] = 'Authorization: Bearer ' . $token;
        }

        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_FOLLOWLOCATION => true,
            CURLOPT_TIMEOUT => 20,
            CURLOPT_CONNECTTIMEOUT => 8,
            CURLOPT_HTTPHEADER => $headers,
        ]);
        $body = curl_exec($ch);
        $code = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
        $err = curl_error($ch);
        curl_close($ch);

        if ($body === false) {
            throw new \RuntimeException('curl failed: ' . $err);
        }
        if ($code < 200 || $code >= 300) {
            throw new \RuntimeException('github http ' . $code);
        }
        $decoded = json_decode($body, true);
        if (!is_array($decoded)) {
            throw new \RuntimeException('bad json');
        }
        return $decoded;
    }

    private function fail(string $message)
    {
        $payload = ['message' => $message];
        if (method_exists($this, 'error')) {
            return $this->error($message);
        }
        return response()->json(['code' => 500, 'message' => $message, 'data' => null], 200);
    }
}
