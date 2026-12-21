<?php

namespace Plugin\XboneUpdate\Controllers;

use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Support\Facades\DB;

/**
 * XBONE 客户端在线更新
 *
 * 版本号 = 提交短哈希（与客户端「版本与更新」页展示一致）。
 * 清单来源：GitHub Release 的产物文件名 XBONE-<hash>-<os>-<arch>.<ext>
 * 历史来源：仓库提交记录（每一条提交即一次构建）
 */
class UpdateController extends Controller
{
    public const VERSION = '1.5.47';


    /** 插件配置缓存（本请求内） */
    private static array $cfgCache = [];

    private function getConfig(string $key, $default = null)
    {
        if (self::$cfgCache === []) {
            self::$cfgCache = array_merge($this->defaultConfig(), $this->loadPluginConfig());
        }
        $value = self::$cfgCache[$key] ?? null;
        if ($value === null || $value === '') {
            $env = getenv('XBONE_' . strtoupper($key));
            if ($env !== false && $env !== '') {
                $value = $env;
            }
        }
        if ($value === null || $value === '') {
            $file = base_path('plugins/XboneUpdate/config.json');
            if (!is_file($file)) {
                $file = __DIR__ . '/../config.json';
            }
            if (is_file($file)) {
                $json = json_decode((string) @file_get_contents($file), true);
                $defaults = is_array($json) ? ($json['config'] ?? []) : [];
                if (isset($defaults[$key]['default'])) {
                    $value = $defaults[$key]['default'];
                }
            }
        }
        return ($value === null || $value === '') ? $default : $value;
    }


    /** 不依赖面板配置的内建默认值 */
    private function defaultConfig(): array
    {
        return [
            'repo' => 'planessr/XBONE',
            'release_tag' => 'latest',
            'proxy_prefix' => '',
            'cache_ttl' => 60,
            'mirror_dir' => '',
            'min_supported' => '',
            'notes_map' => [],
            'admin_token' => '',
        ];
    }

    private function settingsPath(): string
    {
        return $this->mirrorDir() . '/settings.json';
    }

    private function loadSettings(): array
    {
        $path = $this->settingsPath();
        if (!is_file($path)) {
            return [];
        }
        $data = json_decode((string) @file_get_contents($path), true);
        return is_array($data) ? $data : [];
    }

    private function saveSettings(array $data): bool
    {
        $json = json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRETTY_PRINT);
        if ($json === false) {
            return false;
        }
        $path = $this->settingsPath();
        if (@file_put_contents($path . '.tmp', $json, LOCK_EX) === false) {
            return false;
        }
        @chmod($path . '.tmp', 0640);
        return @rename($path . '.tmp', $path);
    }

    /** 从面板插件表里读用户填的配置 */
    private function loadPluginConfig(): array
    {
        $out = [];
        foreach (['XboneUpdate', 'xbone_update', 'xbone-update'] as $code) {
            try {
                $row = DB::table('plugins')->where('code', $code)->first();
            } catch (\Throwable $e) {
                return $out;
            }
            if ($row === null) {
                continue;
            }
            $raw = $row->config ?? null;
            if (is_string($raw) && $raw !== '') {
                $decoded = json_decode($raw, true);
                if (is_array($decoded)) {
                    foreach ($decoded as $k => $v) {
                        if (is_array($v) && array_key_exists('value', $v)) {
                            $v = $v['value'];
                        }
                        $out[$k] = $v;
                    }
                }
            } elseif (is_array($raw)) {
                $out = $raw;
            }
            break;
        }
        $page = $this->loadSettings();
        foreach ($page as $k => $v) {
            if ($v !== '' && $v !== null) {
                $out[$k] = $v;
            }
        }
        return $out;
    }

    private function success($data, string $message = 'ok')
    {
        return response()->json(['code' => 200, 'message' => $message, 'data' => $data]);
    }

    private function fail(string $message, int $code = 500)
    {
        return response()->json(['code' => $code, 'message' => $message, 'data' => null]);
    }

    private const CACHE_KEY = 'xbone_update_manifest_v1';
    private const BACKUP_KEY = 'xbone_update_manifest_backup_v1';

    /** 探针：继承插件基类，用来对比是否基类/中间件卡住 */
    public function ping()
    {
        return response()->json([
            'ok' => true,
            'base' => 'plugin',
            'php' => PHP_VERSION,
            'time' => date('c'),
        ]);
    }

    /** 官网下载页枚举：客户端各平台安装包 + 软路由 ipk（后台列表只显示 XBONE-*，这里是全量） */
    private function siteFiles(): array
    {
        $out = [];
        $seen = [];
        $patterns = ['XBONE-*', 'xbone-panel-*'];
        foreach ($patterns as $pattern) {
            foreach (glob($this->mirrorDir() . '/' . $pattern) ?: [] as $file) {
                if (!is_file($file)) {
                    continue;
                }
                $base = basename($file);
                if (isset($seen[$base])) {
                    continue;
                }
                if (!preg_match('/\.(apk|exe|msi|zip|dmg|deb|rpm|appimage|ipk)$/i', $base)) {
                    continue;
                }
                $ver = '';
                if (preg_match('/^(?:XBONE|xbone-panel)-([0-9a-fA-F]{7,40})-/', $base, $m)) {
                    $ver = strtolower($m[1]);
                }
                $seen[$base] = true;
                $out[] = [
                    'name' => $base,
                    'size' => (int) @filesize($file),
                    'mtime' => (int) @filemtime($file),
                    'version' => $ver,
                ];
            }
        }
        usort($out, function ($a, $b) {
            return $b['mtime'] <=> $a['mtime'];
        });
        return $out;
    }

    /** 官网下载页用的公开数据：最新版本、更新说明、各平台最新包地址 */
    public function site(Request $request)
    {
        try {
            return $this->success($this->buildSite())
                ->header('Access-Control-Allow-Origin', '*')
                ->header('Access-Control-Allow-Methods', 'GET, OPTIONS')
                ->header('Cache-Control', 'no-store, max-age=0');
        } catch (\Throwable $e) {
            return $this->fail('site data unavailable: ' . $e->getMessage())
                ->header('Access-Control-Allow-Origin', '*')
                ->header('Cache-Control', 'no-store, max-age=0');
        }
    }

    private function buildSite(): array
    {
        $releases = $this->loadAdminReleases();
        $latest = $releases[0] ?? [];
        $platforms = ['android' => [], 'ios' => [], 'macos' => [], 'windows' => [], 'linux-desktop' => [], 'linux' => []];
        // 同一平台、同一形态、同一架构只留最新一份；否则镜像里堆着的历史构建会让下载页出现一排一模一样的按钮
        $kept = [];
        // 每个平台自己的版本/日期（按该平台最新包的构建哈希与时间），不再全部套用最新发布记录
        $platformMeta = [];
        foreach ($this->siteFiles() as $file) {
            $info = $this->siteFileInfo($file['name'], $file['version'], $file['size']);
            if ($info === null) {
                continue;
            }
            $platform = $info['platform'];
            $slot = $info['kind'] . ':' . $info['arch'];
            if (isset($kept[$platform][$slot])) {
                continue;
            }
            $kept[$platform][$slot] = true;
            $date = $file['mtime'] > 0 ? gmdate('Y-m-d', $file['mtime']) : '';
            $platforms[$platform][] = [
                'name' => $file['name'],
                'kind' => $info['kind'],
                'arch' => $info['arch'],
                'label' => $info['label'],
                'size' => $file['size'],
                'version' => $file['version'],
                'date' => $date,
                'url' => $this->downloadUrlFor($file['name']),
            ];
            if (!isset($platformMeta[$platform])) {
                // siteFiles() 按修改时间从新到旧，第一次出现的文件就是该平台最新的
                $platformMeta[$platform] = [
                    'version' => $file['version'],
                    'date' => $date,
                    'build' => $file['name'],
                    'size' => $file['size'],
                ];
            }
        }
        $notes = array_values(array_filter(array_map('strval', (array) ($latest['notes'] ?? []))));
        return [
            'name' => 'XBONE',
            'version' => (string) ($latest['version'] ?? ''),
            'published_at' => (string) ($latest['published_at'] ?? ''),
            'notes' => $notes,
            'platforms' => $platforms,
            'platform_meta' => $platformMeta,
            'install' => $this->buildInstallBlock($platforms),
            'site' => $this->publicBase(),
        ];
    }

    /**
     * 安装包文件名 → 后台「下载地址」表单的键。
     * 键必须和表单字段一一对应，否则地址填不进去（历史上软路由整栏空白就是这个原因）。
     * 例：XBONE-72f0b2d-linux-amd64.AppImage → linux-amd64-appimage
     *     XBONE-72f0b2d-windows-amd64-portable.zip → windows-amd64-portable
     */
    private function fileKey(string $name): string
    {
        $n = strtolower($name);
        $ext = strtolower((string) pathinfo($n, PATHINFO_EXTENSION));
        $stem = $ext !== '' ? substr($n, 0, -(strlen($ext) + 1)) : $n;
        $parts = explode('-', $stem);
        $os = $parts[2] ?? '';
        $detail = implode('-', array_slice($parts, 3));

        $arch = 'amd64';
        if (str_contains($detail, 'arm64') || str_contains($detail, 'aarch64')) {
            $arch = 'arm64';
        } elseif (str_contains($detail, 'armv7') || str_contains($detail, 'v7a') || str_contains($detail, 'armhf')) {
            $arch = 'arm32';
        } elseif (str_contains($detail, 'arm')) {
            $arch = 'arm32';
        }

        if ($os === 'windows') {
            return str_contains($detail, 'portable') ? 'windows-amd64-portable' : 'windows-amd64-setup';
        }
        if ($os === 'linux') {
            $form = $ext === 'deb' ? 'deb' : ($ext === 'rpm' ? 'rpm' : 'appimage');
            return 'linux-' . $arch . '-' . $form;
        }
        return trim($os . '-' . $arch, '-');
    }

    /** 安装包文件名 → 官网下载页要的平台/形态/架构 */
    private function siteFileInfo(string $name, string $version, int $size): ?array
    {
        $n = strtolower($name);
        if (str_ends_with($n, '.apk')) {
            $arm32 = str_contains($n, 'v7a') || str_contains($n, 'armv7') || str_contains($n, 'armeabi');
            return ['platform' => 'android', 'kind' => 'apk', 'arch' => $arm32 ? 'arm32' : 'arm64',
                'label' => $arm32 ? '32 位 APK（电视 / 老设备）' : '64 位 APK'];
        }
        if (str_ends_with($n, '.dmg')) {
            $intel = str_contains($n, 'amd64') || str_contains($n, 'x86_64') || str_contains($n, 'intel');
            return ['platform' => 'macos', 'kind' => 'dmg', 'arch' => $intel ? 'amd64' : 'arm64',
                'label' => $intel ? 'Intel 芯片版 DMG' : 'Apple 芯片版 DMG'];
        }
        if (str_ends_with($n, '.exe') || str_ends_with($n, '.msi')) {
            return ['platform' => 'windows', 'kind' => 'setup', 'arch' => 'amd64', 'label' => '安装版'];
        }
        if (str_ends_with($n, '.zip') && str_contains($n, 'windows')) {
            return ['platform' => 'windows', 'kind' => 'portable', 'arch' => 'amd64', 'label' => '便携版 zip'];
        }
        if (str_ends_with($n, '.deb')) {
            return ['platform' => 'linux-desktop', 'kind' => 'deb', 'arch' => 'amd64', 'label' => 'DEB（Ubuntu / Debian 等）'];
        }
        if (str_ends_with($n, '.rpm')) {
            return ['platform' => 'linux-desktop', 'kind' => 'rpm', 'arch' => 'amd64', 'label' => 'RPM（Fedora / RHEL 等）'];
        }
        if (str_ends_with($n, '.appimage')) {
            return ['platform' => 'linux-desktop', 'kind' => 'appimage', 'arch' => 'amd64', 'label' => 'AppImage（通用）'];
        }
        // 软路由面板裸二进制（无扩展名）：xbone-panel-<hash>-linux-<arch>
        // 终端里 install.sh 拉的就是它，必须出现在下载页/发布页
        if (preg_match('/^xbone-panel-[0-9a-f]{6,40}-linux-([a-z0-9]+)$/', $n, $mb)) {
            $arch = $mb[1];
            return ['platform' => 'linux', 'kind' => 'bin', 'arch' => $arch,
                'label' => '软路由 / Linux 裸二进制（' . $arch . '，脚本更新用）'];
        }
        if (str_ends_with($n, '.ipk')) {
            if (str_contains($n, 'amd64') || str_contains($n, 'x86_64')) {
                return ['platform' => 'linux', 'kind' => 'ipk', 'arch' => 'amd64', 'label' => 'x86_64 软路由（.ipk）'];
            }
            if (str_contains($n, 'arm64') || str_contains($n, 'aarch64')) {
                return ['platform' => 'linux', 'kind' => 'ipk', 'arch' => 'arm64', 'label' => 'ARM64 软路由（.ipk）'];
            }
            if (str_contains($n, 'armv7') || str_contains($n, 'armhf')) {
                return ['platform' => 'linux', 'kind' => 'ipk', 'arch' => 'armv7', 'label' => 'ARMv7 软路由（.ipk）'];
            }
            return ['platform' => 'linux', 'kind' => 'ipk', 'arch' => 'amd64', 'label' => '软路由固件包（.ipk）'];
        }
        return null;
    }

    /**
     * 官网下载页的「命令安装」信息：默认由插件按当前域名/加速前缀自动拼，
     * 后台「下载页安装命令」填了内容就以下发的为准（改一次，下载页自动跟随）。
     */
    private function buildInstallBlock(array $platforms): array
    {
        $router = [];
        foreach ($platforms['linux'] as $candidate) {
            if (str_contains(strtolower((string) ($candidate['name'] ?? '')), 'amd64')) {
                $router = $candidate;
                break;
            }
        }
        if ($router === []) {
            $router = $platforms['linux'][0] ?? [];
        }
        $tag = trim((string) $this->getConfig('release_tag', 'latest')) ?: 'latest';
        $scriptRaw = 'https://github.com/planessr/XBONE/releases/download/' . $tag . '/install.sh';
        $proxy = trim((string) $this->getConfig('proxy_prefix', ''));
        $scriptUrl = $proxy !== ''
            ? rtrim($proxy, '/') . '/' . $scriptRaw
            : $scriptRaw;
        $auto = 'curl -fsSL ' . $scriptUrl . ' | sh';
        $custom = trim((string) $this->getConfig('install_cmd', ''));
        $fileName = (string) ($router['name'] ?? '');
        // 服务器已镜像 install.sh：命令与脚本地址全部走自己的域名，客户端/软路由不碰 GitHub，也不经过任何公共加速代理
        $selfBase = rtrim($this->publicBase(), '/') . $this->basePath() . '/download';
        $selfScript = $selfBase . '/install.sh';
        if (is_file($this->mirrorDir() . '/install.sh')) {
            $auto = 'curl -fsSL ' . $selfScript . ' | XBONE_BASE=' . $selfBase . ' sh';
            $scriptUrl = $selfScript;
        }
        return [
            'router' => [
                'one_liner' => $custom !== '' ? $custom : $auto,
                'auto' => $auto,
                'custom' => $custom !== '',
                'script_url' => $scriptUrl,
                'file' => $fileName,
                'version' => (string) ($router['version'] ?? ''),
                'url' => (string) ($router['url'] ?? ''),
                'opkg' => $fileName !== '' ? 'opkg install --force-reinstall ' . $fileName : '',
            ],
            'generated_at' => gmdate('c'),
        ];
    }

    public function manifest(Request $request)
    {
        try {
            $data = $this->buildManifest();
            // 每个平台只看得到自己那一份：单独打了一个平台，不该让别的平台也跟着提示更新
            $data = $this->filterForPlatform(
                $data,
                strtolower((string) $request->query('os', '')),
                strtolower((string) $request->query('arch', '')),
                (string) $request->query('build', ''),
                (string) $request->query('built_at', '')
            );
            $data['force'] = $this->isForce(
                (string) $request->query('build', ''),
                $data
            );
            return $this->success($data);
        } catch (\Throwable $e) {
            $backup = $this->cacheGet(self::BACKUP_KEY);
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
     * 允许对外提供下载的文件名：
     *  - 客户端包 XBONE-<hash>-<os>-<detail>.<ext>
     *  - 软路由面板 xbone-panel-<hash>-router-<arch>.ipk（OpenWrt 固件包）
     *  - 软路由面板 xbone-panel-<hash>-linux-<arch>（裸二进制，无扩展名）
     */
    private function isPackageName(string $name): bool
    {
        if (preg_match('/^XBONE-[0-9a-fA-F]{7,40}-[A-Za-z0-9._-]+$/', $name)) {
            return true;
        }
        if ($name === 'install.sh') {
            return true;
        }
        return (bool) preg_match(
            '/^xbone-panel-[0-9a-fA-F]{6,40}-(router-[a-z0-9]+\.ipk|linux-[a-z0-9]+)$/',
            $name
        );
    }

    /**
     * 下载：redirect 模式直接 302（可拼加速前缀），proxy 模式由服务器中转并透传 Range
     */
    /**
     * 固定别名 xbone-panel-linux-<arch> → 解析成服务器上最新的带哈希文件。
     * 终端安装脚本用固定别名即可永远装到最新一版，不必先查 GitHub 拿哈希名
     * （路由器多半连不上 api.github.com，那一步失败就会退回去装旧包）。
     */
    private function resolvePanelAlias(string $name): ?string
    {
        if (!preg_match('/^xbone-panel-linux-([a-z0-9]+)$/i', $name, $m)) {
            return null;
        }
        $arch = strtolower($m[1]);
        $best = '';
        $bestTs = 0;
        // 1) 先从 GitHub 判断线上最新是哪一版（服务器侧通常可访问）
        try {
            $release = $this->fetchRelease();
            foreach (($release['assets'] ?? []) as $asset) {
                $an = (string) ($asset['name'] ?? '');
                if (!preg_match('/^xbone-panel-([0-9a-fA-F]{6,40})-linux-' . $arch . '$/i', $an, $am)) {
                    continue;
                }
                $ts = strtotime((string) ($asset['updated_at'] ?? $asset['created_at'] ?? '')) ?: 0;
                if ($ts >= $bestTs) {
                    $bestTs = $ts;
                    $best = $an;
                }
            }
        } catch (\Throwable $e) {
            $best = '';
        }
        if ($best !== '') {
            $local = $this->mirrorDir() . '/' . $best;
            if (!is_file($local)) {
                $this->fetchFromRelease($best);
                clearstatcache(true, $local);
            }
            return $best;
        }
        // 2) GitHub 不可达时退回镜像目录里最新的一个
        foreach (glob($this->mirrorDir() . '/xbone-panel-*-linux-' . $arch) ?: [] as $f) {
            $ts = @filemtime($f) ?: 0;
            if ($ts >= $bestTs) {
                $bestTs = $ts;
                $best = basename($f);
            }
        }
        return $best !== '' ? $best : null;
    }

    public function download(Request $request, string $name)
    {
        if (preg_match('/^xbone-panel-linux-[a-z0-9]+$/i', $name)) {
            $resolved = $this->resolvePanelAlias($name);
            if ($resolved === null) {
                return response('服务器上还没有该架构的面板包：' . $name, 404);
            }
            $name = $resolved;
        }
        if (!$this->isPackageName($name)) {
            return response('bad name', 400);
        }
        $local = $this->mirrorDir() . '/' . $name;
        // 镜像里没有就当场从 GitHub Release 补下来并落盘：
        // 客户端/软路由永远只连自己的域名，不必等后台「检测更新」，也不会因为
        // 镜像暂时没同步就 404（软路由更新面板反复下载失败就是这个原因）。
        if (!is_file($local)) {
            $this->fetchFromRelease($name);
            clearstatcache(true, $local);
        }
        if (is_file($local)) {
            // 交给框架的 BinaryFileResponse：自带 Range/断点续传，不会出现手工 header 冲突
            return response()->download(
                $local,
                $name,
                [
                    'Content-Type' => preg_match('/\.apk$/i', $name)
                        ? 'application/vnd.android.package-archive'
                        : 'application/octet-stream',
                    'Cache-Control' => 'public, max-age=86400',
                ],
                'attachment'
            );
        }
        return response(
            '这个包在服务器与 GitHub 上都不存在：' . $name,
            404
        );
    }

    /**
     * 从 GitHub Release 拉取单个资产并写入镜像目录。
     * 成功返回 true；GitHub 上没有该名字、或网络/权限问题返回 false。
     */
    private function fetchFromRelease(string $name): bool
    {
        $repo = trim((string) $this->getConfig('repo', 'planessr/XBONE')) ?: 'planessr/XBONE';
        $tag = trim((string) $this->getConfig('release_tag', 'latest')) ?: 'latest';
        $url = 'https://github.com/' . $repo . '/releases/download/' . $tag . '/' . rawurlencode($name);
        $dir = $this->mirrorDir();
        if (!is_dir($dir) || !is_writable($dir)) {
            return false;
        }
        $tmp = $dir . '/.fetch-' . md5($name) . '.part';
        @unlink($tmp);
        @set_time_limit(0);
        $cmd = 'curl -fsSL --connect-timeout 10 --max-time 600 -o '
            . escapeshellarg($tmp) . ' ' . escapeshellarg($url) . ' 2>/dev/null';
        $code = 1;
        @exec($cmd, $out, $code);
        clearstatcache(true, $tmp);
        // 明显不是安装包（错误页等）就丢掉
        if ($code !== 0 || !is_file($tmp) || filesize($tmp) < 1024) {
            @unlink($tmp);
            return false;
        }
        return @rename($tmp, $dir . '/' . $name);
    }


    /**
     * 版本探针：重复刷新可以判断后端是不是多实例、代码版本是否一致。
     */
    public function ver()
    {
        return response()->json([
            'ok' => true,
            'version' => self::VERSION,
            'host' => gethostname() ?: '',
            'pid' => getmypid(),
            'php' => PHP_VERSION,
            'sapi' => PHP_SAPI,
            'opcache' => function_exists('opcache_get_status') ? (bool) @opcache_get_status(false) : false,
            'file_mtime' => date('c', (int) @filemtime(__FILE__)),
            'time' => date('c'),
        ]);
    }

    // ------------------------------------------------------------------
    // 时间：库里一律存 UTC，页面上一律显示北京时间
    // ------------------------------------------------------------------

    private const TZ = 'Asia/Shanghai';

    private function toLocalInput(string $iso): string
    {
        $ts = strtotime($iso);
        if ($ts === false) {
            return '';
        }
        $dt = new \DateTime('@' . $ts);
        $dt->setTimezone(new \DateTimeZone(self::TZ));
        return $dt->format('Y-m-d H:i');
    }

    private function fromLocalInput(string $value): string
    {
        $value = trim($value);
        if ($value === '') {
            return gmdate('c');
        }
        $dt = date_create($value, new \DateTimeZone(self::TZ));
        if ($dt === false) {
            return gmdate('c');
        }
        $dt->setTimezone(new \DateTimeZone('UTC'));
        return $dt->format('c');
    }

    // ------------------------------------------------------------------
    // 进度（检测/下载时页面轮询这个）
    // ------------------------------------------------------------------

    /** @var array{0:int,1:int}|null 当前文件在整体进度里占的区间 */
    private $progressSpan = null;

    private function progressPath(): string
    {
        return $this->mirrorDir() . '/.progress.json';
    }

    private function progressWrite(int $percent, string $message, bool $running = true, ?string $error = null): void
    {
        $state = [
            'running' => $running,
            'percent' => max(0, min(100, $percent)),
            'message' => $message,
            'error' => $error,
            'updated_at' => gmdate('c'),
        ];
        $json = json_encode($state, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        if ($json !== false) {
            @file_put_contents($this->progressPath() . '.tmp', $json, LOCK_EX);
            @rename($this->progressPath() . '.tmp', $this->progressPath());
        }
    }

    private function progressFail(string $message): void
    {
        $this->progressWrite(100, $message, false, $message);
        $this->progressSpan = null;
    }

    /** 页面轮询用：返回当前进度 */
    public function progress(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response()->json(['code' => 403, 'message' => 'forbidden', 'data' => null]);
        }
        $raw = @file_get_contents($this->progressPath());
        $data = $raw ? json_decode($raw, true) : null;
        if (!is_array($data)) {
            $data = ['running' => false, 'percent' => 0, 'message' => '', 'error' => null, 'updated_at' => ''];
        }
        return response()->json(['code' => 200, 'message' => 'ok', 'data' => $data]);
    }

    // ------------------------------------------------------------------
    // 文件缓存（不依赖 Redis）
    // ------------------------------------------------------------------

    private function cachePath(string $key): string
    {
        return $this->mirrorDir() . '/.cache-' . preg_replace('/[^a-z0-9_]/i', '', $key) . '.json';
    }

    private function cacheGet(string $key)
    {
        $path = $this->cachePath($key);
        if (!is_file($path)) {
            return null;
        }
        $raw = @file_get_contents($path);
        if ($raw === false || $raw === '') {
            return null;
        }
        $data = json_decode($raw, true);
        if (!is_array($data) || !isset($data['expires'])) {
            return null;
        }
        if ((int) $data['expires'] < time()) {
            return null;
        }
        return $data['value'] ?? null;
    }

    private function cachePut(string $key, $value, int $ttl): void
    {
        $payload = json_encode(
            ['expires' => time() + max(1, $ttl), 'value' => $value],
            JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES
        );
        if ($payload === false) {
            return;
        }
        $path = $this->cachePath($key);
        @file_put_contents($path . '.tmp', $payload, LOCK_EX);
        @rename($path . '.tmp', $path);
    }

    private function cacheForget(): void
    {
        @unlink($this->cachePath(self::CACHE_KEY));
        @unlink($this->cachePath(self::BACKUP_KEY));
    }

    /** 把一个包缓存到本地，已存在且大小一致就跳过 */
    private function cacheAsset(string $name, string $url, int $expectedSize, ?string $label = null): bool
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
                    if ($this->downloadTo($url, $tmp, $label)) {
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

    private function downloadTo(string $url, string $dest, ?string $label = null): bool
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
                CURLOPT_NOPROGRESS => false,
                CURLOPT_USERAGENT => 'XBONE-Update-Plugin',
            ]);
            if ($label !== null) {
                $span = $this->progressSpan;
                curl_setopt($ch, CURLOPT_PROGRESSFUNCTION, function ($c, $total, $now) use ($label, $span) {
                    $total = (int) $total;
                    $now = (int) $now;
                    if ($total <= 0) {
                        return 0;
                    }
                    $ratio = $now / $total;
                    if (is_array($span)) {
                        $pct = (int) round($span[0] + $ratio * $span[1]);
                    } else {
                        $pct = (int) round($ratio * 100);
                    }
                    $mb = $now / 1048576;
                    $mbAll = $total / 1048576;
                    $this->progressWrite($pct, sprintf('下载 %s  %.1f / %.1f MB', $label, $mb, $mbAll));
                    return 0;
                });
            }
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
        // 注意：这里不能再读 getConfig，否则 settingsPath → mirrorDir → getConfig 会递归
        $dir = trim((string) getenv('XBONE_MIRROR_DIR'));
        if ($dir === '') {
            $dir = (string) storage_path('app/xbone-updates');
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
    /** 当前请求走的是哪套前缀（正式组或备用组） */
    /**
     * 对外域名：优先用设置里填的，其次用当前请求的域名。
     * Laravel 的 url() 取的是 APP_URL，本站是 api.icool.fyi，跟面板域名不一致，不能直接用。
     */
    private function publicBase(): string
    {
        $cfg = trim((string) $this->getConfig('public_url', ''));
        if ($cfg !== '') {
            return rtrim($cfg, '/');
        }
        try {
            $origin = (string) request()->getSchemeAndHttpHost();
        } catch (\Throwable $e) {
            $origin = '';
        }
        if ($origin !== '') {
            return rtrim($origin, '/');
        }
        return rtrim((string) config('app.url'), '/');
    }

    private function downloadUrlFor(string $name): string
    {
        return $this->publicBase() . $this->basePath() . '/download/' . rawurlencode($name);
    }

    private function basePath(): string
    {
        try {
            $path = (string) request()->getPathInfo();
            if ($path === '') {
                // 少数 SAPI 下 getPathInfo() 为空，退回 path()
                $path = '/' . ltrim((string) request()->path(), '/');
            }
        } catch (\Throwable $e) {
            $path = '';
        }
        if (str_starts_with(strtolower($path), '/app')) {
            // 保持用户实际访问的大小写（有人用 /app，有人用 /APP）
            return str_starts_with($path, '/APP') ? '/APP' : '/app';
        }
        return str_starts_with($path, '/api/v1/xbone-u')
            ? '/api/v1/xbone-u'
            : '/api/v1/xbone/update';
    }


    /** 发布页地址（/APP 就是页面本身） */
    private function pagePath(): string
    {
        $base = $this->basePath();
        // /APP 与 /app 都是发布页入口，不能再接 /admin（那两套只注册了 /APP 和 /app 本身）
        return $this->isAppEntry($base) ? $base : $base . '/admin';
    }

    /** 当前是不是从 /APP 或 /app 这套入口进来（大小写都算） */
    private function isAppEntry(string $base): bool
    {
        return str_starts_with(strtolower($base), '/app');
    }

    /** 动作地址（save/check/login...） */
    private function actionPath(string $name): string
    {
        $base = $this->basePath();
        // 从 /app 进来就继续用 /app/*，从 /APP 进来就用 /APP/*，两种路由都注册过
        return $this->isAppEntry($base) ? rtrim($base, '/') . '/' . $name : $base . '/admin/' . $name;
    }

    private function normArch(string $arch): string
    {
        $a = strtolower($arch);
        // 文件名里可能带形态后缀（windows-amd64-setup / linux-amd64-appimage），只取架构本身
        foreach (['-setup', '-portable', '-deb', '-rpm', '-appimage', '-dmg', '-apk', '-zip'] as $suffix) {
            if (str_ends_with($a, $suffix)) {
                $a = substr($a, 0, -strlen($suffix));
            }
        }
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
            // 手工记录的下载地址必须真的有对应文件，否则就是幽灵版本（会让客户端反复提示更新）
            // 历史记录里可能存着别的域名（比如 APP_URL 那个 api.icool.fyi），读出来时纠正成本站域名
            foreach ($files as $k => $v) {
                $b = basename(parse_url($v, PHP_URL_PATH) ?: '');
                if ($b !== '') {
                    $files[$k] = $this->downloadUrlFor($b);
                }
            }
            // 文件名里必须带这个版本号，否则就是“换了版本号却指向旧包”的幽灵记录
            $hasFile = false;
            foreach ($files as $v) {
                $name = basename(parse_url($v, PHP_URL_PATH) ?: '');
                if ($name === '' || !is_file($this->mirrorDir() . '/' . $name)) {
                    continue;
                }
                // 面板包和客户端包是两条构建线，哈希本来就不同：
                // 面板文件只校验存在，不再要求文件名里带这条记录的版本号，
                // 否则面板包会被当成“幽灵记录”整条丢掉（发布页看不到、面板也查不到更新）
                $isPanelFile = stripos($name, 'xbone-panel-') === 0;
                if (!$isPanelFile && stripos($name, $version) === false) {
                    continue;
                }
                $hasFile = true;
                break;
            }
            // 包已经不在服务器上的老版本：照样列进历史（只展示版本号和说明），
            // 标记 available=false，避免客户端把它当成可下载目标
            
            $entry = [
                'version' => $version,
                'build' => $version,
                'published_at' => (string) ($item['published_at'] ?? ''),
                'notes' => (string) ($item['notes'] ?? ''),
                'size' => isset($item['size']) ? (int) $item['size'] : null,
                'sha256' => isset($item['sha256']) ? (string) $item['sha256'] : null,
                'downloads' => $files,
                'manual' => true,
                'available' => $hasFile,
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
        // 手工记录排最前（发布即生效），其余按原顺序；
        // latest 要挑包还在服务器上的那条，否则客户端会提示更新到下载不了的老版本
        $latest = null;
        foreach ($history as $item) {
            if (!empty($item['available'])) {
                $latest = $item;
                break;
            }
        }
        if ($latest === null) {
            $latest = $history[0];
        }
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


    /** 口令来源：服务器文件 > 插件配置 > 环境变量；可在页面上自己设一次，不依赖面板配置 */
    /** 内置口令：开箱即用，页面里也能改成自己的 */
    private const BUILTIN_TOKEN = 'xbone2026';

    private function adminToken(): string
    {
        $file = $this->mirrorDir() . '/.admin_token';
        if (is_file($file)) {
            $val = trim((string) @file_get_contents($file));
            if ($val !== '') {
                return $val;
            }
        }
        $cfg = trim((string) $this->getConfig('admin_token', ''));
        if ($cfg !== '') {
            return $cfg;
        }
        $env = getenv('XBONE_ADMIN_TOKEN');
        if ($env !== false && trim($env) !== '') {
            return trim($env);
        }
        return self::BUILTIN_TOKEN;
    }

    /** 私密路径：/APP/<口令> 直接进入，不知道口令的人打不开 */
    public function adminKey(Request $request, string $key)
    {
        if (!hash_equals($this->adminToken(), $key)) {
            abort(404);
        }
        $cookie = cookie(
            'xbone_admin',
            $this->adminCookieValue($this->adminToken()),
            60 * 24 * 30,
            '/',
            null,
            $request->isSecure(),
            true,
            false,
            'lax'
        );
        return redirect($this->pagePath())->withCookie($cookie);
    }

    private function setAdminToken(string $token): bool
    {
        $file = $this->mirrorDir() . '/.admin_token';
        if (@file_put_contents($file, $token . "\n", LOCK_EX) === false) {
            return false;
        }
        @chmod($file, 0600);
        return true;
    }

    private function adminAuthorized(Request $request): bool
    {
        $token = $this->adminToken();
        if ($token === '') {
            // 没设口令时只认面板里已登录的管理员，避免裸奔
            return $this->panelAdmin();
        }
        $given = (string) $request->query('token', '');
        if ($given === '') {
            $given = (string) $request->header('X-Admin-Token', '');
        }
        if ($given !== '' && hash_equals($token, $given)) {
            return true;
        }
        $cookie = (string) $request->cookie('xbone_admin', '');
        if ($cookie !== '' && hash_equals($this->adminCookieValue($token), $cookie)) {
            return true;
        }
        return $this->panelAdmin();
    }

    /** 面板后台已登录的管理员可直接进发布页，不用输口令 */
    private function panelAdmin(): bool
    {
        try {
            foreach (['admin', 'web'] as $guard) {
                $auth = auth($guard);
                if (!$auth->check()) {
                    continue;
                }
                $user = $auth->user();
                if ($user === null) {
                    continue;
                }
                $isAdmin = $user->is_admin ?? null;
                if ($isAdmin !== null) {
                    if ((bool) $isAdmin) {
                        return true;
                    }
                    continue;
                }
                if (method_exists($user, 'hasRole') && $user->hasRole('admin')) {
                    return true;
                }
            }
        } catch (\Throwable $e) {
            return false;
        }
        return false;
    }

    private function adminCookieValue(string $token): string
    {
        return hash_hmac(
            'sha256',
            'xbone_admin|' . $token,
            (string) config('app.key', 'xbone-update')
        );
    }

    /** 用口令登录一次，之后靠 cookie 免输 */
    public function adminLogin(Request $request)
    {
        $token = $this->adminToken();
        $given = trim((string) $request->input('token', ''));
        // 还没有口令时，这个表单用于「设置口令」
        if ($token === '') {
            if (strlen($given) < 8) {
                return redirect($this->pagePath() . '?e=2');
            }
            if (!$this->setAdminToken($given)) {
                return redirect($this->pagePath() . '?e=3');
            }
            $cookie = cookie(
                'xbone_admin',
                $this->adminCookieValue($given),
                60 * 24 * 30,
                '/',
                null,
                $request->isSecure(),
                true,
                false,
                'lax'
            );
            return redirect($this->pagePath())->withCookie($cookie);
        }
        if ($token === '' || $given === '' || !hash_equals($token, $given)) {
            return redirect($this->pagePath() . '?e=1');
        }
        $cookie = cookie(
            'xbone_admin',
            $this->adminCookieValue($token),
            60 * 24 * 30,
            '/',
            null,
            $request->isSecure(),
            true,
            false,
            'lax'
        );
        return redirect($this->pagePath())->withCookie($cookie);
    }

    /** 后台页面：填哈希 + 更新说明 + 各平台包地址 */
    public function admin(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return $this->renderLogin(
                (string) $request->query('e', ''),
                $this->adminToken() === ''
            );
        }
        $token = (string) $request->query('token', '');
        $q = $token !== '' ? '?token=' . rawurlencode($token) : '';
        try {
            $origin = $request->getSchemeAndHttpHost();
        } catch (\Throwable $e) {
            $origin = '';
        }
        $releases = $this->loadAdminReleases();
        $latest = $releases[0] ?? [];
        $files = is_array($latest['files'] ?? null) ? $latest['files'] : [];
        $rows = '';
        foreach ($releases as $item) {
            $v = htmlspecialchars((string) ($item['version'] ?? ''), ENT_QUOTES);
            $d = htmlspecialchars((string) ($item['published_at'] ?? ''), ENT_QUOTES);
            $n = htmlspecialchars((string) ($item['notes'] ?? ''), ENT_QUOTES);
            $rows .= '<tr><td class="v">' . $v . '</td><td class="t" data-utc="' . $d . '">' . $d
                . '</td><td class="notes">' . nl2br($n) . '</td></tr>';
        }
        if ($rows === '') {
            $rows = '<tr><td colspan="3" class="empty">还没有手工发布的版本</td></tr>';
        }
        $platforms = [
            'android-arm64' => 'Android arm64 (apk)',
            'android-arm32' => 'Android armv7 (apk，电视 / 老设备)',
            'windows-amd64-setup' => 'Windows amd64 安装版 (exe)',
            'windows-amd64-portable' => 'Windows amd64 便携版 (zip)',
            'macos-arm64' => 'macOS Apple 芯片 (dmg)',
            'macos-amd64' => 'macOS Intel (dmg)',
            'linux-amd64-deb' => 'Linux amd64 (deb)',
            'linux-amd64-rpm' => 'Linux amd64 (rpm)',
            'linux-amd64-appimage' => 'Linux amd64 (AppImage)',
            'router-amd64' => '软路由面板 x86_64 (ipk)',
            'router-arm64' => '软路由面板 ARM64 (ipk)',
            'router-armv7' => '软路由面板 ARMv7 (ipk)',
            // 裸二进制：路由器上的 install.sh 拉的就是这三个，缺了就等于没法脚本更新
            'panel-linux-amd64' => '软路由面板 x86_64 裸二进制 (脚本更新用)',
            'panel-linux-arm64' => '软路由面板 ARM64 裸二进制 (脚本更新用)',
            'panel-linux-armv7' => '软路由面板 ARMv7 裸二进制 (脚本更新用)',
        ];
        // 老记录用的旧键，读出来兼容
        $legacy = [
            'router-amd64' => 'router',
            'windows-amd64-setup' => 'windows-amd64',
            'linux-amd64-deb' => 'linux-amd64',
        ];
        $inputs = '';
        foreach ($platforms as $key => $label) {
            $raw = (string) ($files[$key] ?? '');
            if ($raw === '' && isset($legacy[$key])) {
                $raw = (string) ($files[$legacy[$key]] ?? '');
            }
            $val = htmlspecialchars($raw, ENT_QUOTES);
            $filled = $raw !== '';
            $inputs .= '<label class="field"><span>' . $label
                . '<i class="pstat' . ($filled ? ' on' : '') . '">'
                . ($filled ? '已填' : '未填') . '</i></span>'
                . '<input name="files[' . $key . ']" value="' . $val . '"'
                . ' placeholder="留空则自动用 GitHub 对应的包"></label>';
        }
        $diag = $this->dirDiag();
        $mirrorFilesCache = $this->mirrorFiles();
        $mirrorBanner = '';
        $delOk = (int) (request()->query('del', 0));
        $delNg = (int) (request()->query('delf', 0));
        if ($delOk > 0 || $delNg > 0) {
            $msg = '已删除 ' . $delOk . ' 个';
            if ($delNg > 0) {
                $why = (string) request()->query('why', '');
                $msg .= '，' . $delNg . ' 个失败' . ($why !== '' ? '：' . $why : '');
            }
            $mirrorBanner = '<div class="' . ($delNg > 0 ? 'notice bad' : 'notice ok') . '">'
                . htmlspecialchars($msg, ENT_QUOTES) . '</div>';
        }
        $mirrorRows = '';
        foreach ($mirrorFilesCache as $file) {
            $name = (string) $file['name'];
            $mb = $file['size'] / 1048576;
            $sizeText = $mb >= 1 ? number_format($mb, 1) . ' MB' : round($file['size'] / 1024) . ' KB';
            $flag = (($file['platform'] ?? '') === 'router')
                ? '<span class="tag">软路由</span>'
                : '';
            $flag .= $file['used']
                ? '<span class="tag on">在用</span>'
                : '<span class="tag">旧包</span>';
            if (empty($file['writable'])) {
                $flag .= '<span class="tag warn">只读</span>';
            }
            $mirrorRows .= '<tr><td><input type="checkbox" class="pick" name="names[]" value="'
                . htmlspecialchars($name, ENT_QUOTES) . '" onchange="pickCount()"></td>'
                . '<td class="mono">' . htmlspecialchars($name, ENT_QUOTES) . '</td>'
                . '<td class="t" data-utc="' . htmlspecialchars((string) $file['mtime'], ENT_QUOTES) . '"></td>'
                . '<td class="v">' . $sizeText . '</td>'
                . '<td>' . $flag . '</td>'
                . '<td><button class="danger" type="submit" name="single" value="'
                . htmlspecialchars($name, ENT_QUOTES) . '">删除</button></td></tr>';
        }
        if ($mirrorRows === '') {
            $mirrorRows = '<tr><td colspan="6" class="empty">服务器上还没有安装包，点「检测更新」拉一个</td></tr>';
        }
        $version = htmlspecialchars((string) ($latest['version'] ?? ''), ENT_QUOTES);
        $notes = htmlspecialchars((string) ($latest['notes'] ?? ''), ENT_QUOTES);
        $published = htmlspecialchars(
            $this->toLocalInput((string) ($latest['published_at'] ?? gmdate('c'))),
            ENT_QUOTES
        );

        $html = '<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">'
            . '<meta name="viewport" content="width=device-width,initial-scale=1">'
            . '<title>XBONE 更新发布</title><style>'
            . 'body{margin:0;background:#080D20;color:#E8ECF8;font:14px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif}'
            . '.wrap{max-width:820px;margin:0 auto;padding:28px 18px 60px}'
            . 'h1{font-size:20px;margin:0 0 4px}.sub{color:#8E9AB8;font-size:12.5px;margin-bottom:20px}.ver{font-size:11px;color:#F2C14E;border:1px solid rgba(242,193,78,.4);border-radius:999px;padding:1px 8px;vertical-align:middle;margin-left:6px}'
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
            . '.danger{background:rgba(239,91,91,.14);color:#FF9A9A;border:1px solid rgba(239,91,91,.35);'
            . 'padding:5px 10px;font-size:12px;border-radius:8px}'
            . '.tag{font-size:11px;color:#8E9AB8;border:1px solid rgba(255,255,255,.12);border-radius:99px;padding:1px 7px}'
            . '.tag.on{color:#8BE2A6;border-color:rgba(139,226,166,.4)}'
            . '.tag.warn{color:#FFC46B;border-color:rgba(255,196,107,.45);margin-left:4px}'
            . '.notice{border-radius:10px;padding:8px 12px;font-size:12.5px;margin:0 0 10px}'
            . '.notice.ok{background:rgba(139,226,166,.12);color:#8BE2A6}'
            . '.notice.bad{background:rgba(239,91,91,.12);color:#FF9A9A;word-break:break-all}'
            . 'details.card>summary{cursor:pointer;list-style:none;display:flex;align-items:center;gap:8px;outline:none}'
            . 'details.card>summary::-webkit-details-marker{display:none}'
            . 'details.card>summary .sum{font-size:14px;font-weight:600;color:#E8ECF8}'
            . 'details.card>summary .cnt{font-size:11.5px;color:#8E9AB8;border:1px solid rgba(255,255,255,.12);'
            . 'border-radius:99px;padding:1px 8px}'
            . 'details.card>summary:after{content:"展开";margin-left:auto;font-size:11.5px;color:#6C7896}'
            . 'details.card[open]>summary:after{content:"收起"}'
            . 'details.card>summary .sum:before{content:"▸ ";color:#6C7896}'
            . 'details.card[open]>summary .sum:before{content:"▾ "}'
            . '.pstat{font-style:normal;font-size:11px;color:#FFC46B;border:1px solid rgba(255,196,107,.4);'
            . 'border-radius:99px;padding:0 7px;margin-left:6px}'
            . '.pstat.on{color:#8BE2A6;border-color:rgba(139,226,166,.4)}'
            . 'details.card details.card{background:rgba(255,255,255,.03);border-color:rgba(255,255,255,.06)}'
            . 'details.card details.card>summary .sum{font-size:13px;font-weight:500;color:#D6DDF0}'
            . '.scroll{max-height:52vh;overflow:auto;margin-top:10px}'
            . '.scroll table td{position:relative}'
            . 'table{width:100%;border-collapse:collapse;font-size:12.5px}'
            . 'td{border-top:1px solid rgba(255,255,255,.06);padding:8px 6px;vertical-align:top;color:#C6CDF0}'
            . 'td.v{color:#F2C14E;font-weight:600;white-space:nowrap}td.notes{color:#8E9AB8}'
            . '.empty{color:#6C7896;text-align:center;padding:18px 0}'
            . '.bar{display:flex;gap:10px;flex-wrap:wrap;margin-top:12px}'
            . '.tip{color:#6C7896;font-size:11.5px;margin-top:8px}'
            . '.prog{margin-top:12px;display:none}.prog.on{display:block}'
            . '.progtrack{height:8px;border-radius:99px;background:rgba(255,255,255,.09);overflow:hidden}'
            . '.progfill{height:100%;width:0;border-radius:99px;background:linear-gradient(90deg,#F2C14E,#E0A72E);transition:width .35s ease}'
            . '.progtext{color:#9AA6C4;font-size:11.5px;margin-top:6px;display:flex;justify-content:space-between;gap:10px}'
            . '.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;word-break:break-all}'
            . '</style></head><body><div class="wrap">'
            . '<h1>XBONE 更新发布 <span class="ver">v' . self::VERSION . '</span></h1>'
            . '<div class="sub">点一次「检测更新」就会把包拉到这台服务器，并自动填好哈希和说明；客户端只从这台服务器取版本和包。</div>'
            . '<details class="card"><summary><span class="sum">拉取设置</span></summary>'
            . '<form method="post" action="' . $this->actionPath('settings') . $q . '">'
            . '<label class="field"><span>GitHub 仓库</span><input name="repo" value="'
            . htmlspecialchars((string) $this->getConfig('repo', 'planessr/XBONE'), ENT_QUOTES)
            . '"></label>'
            . '<label class="field"><span>Release 标签</span><input name="release_tag" value="'
            . htmlspecialchars((string) $this->getConfig('release_tag', 'latest'), ENT_QUOTES)
            . '"></label>'
            . '<label class="field"><span>加速前缀（服务器拉不动 GitHub 时用）</span><input name="proxy_prefix" value="'
            . htmlspecialchars((string) $this->getConfig('proxy_prefix', ''), ENT_QUOTES)
            . '"></label>'
            . '<label class="field"><span>对外域名（客户端下载用的域名，留空自动取当前访问域名）</span>'
            . '<input name="public_url" value="'
            . htmlspecialchars((string) $this->getConfig('public_url', ''), ENT_QUOTES)
            . '" placeholder="https://gly.xbone.fyi"></label>'
            . '<label class="field"><span>GitHub Token（可选）</span><input name="github_token" value="'
            . htmlspecialchars((string) $this->getConfig('github_token', ''), ENT_QUOTES)
            . '"></label>'
            . '<label class="field"><span>改成自己的口令（至少 6 位，留空不改）</span>'
            . '<input name="new_token" placeholder="例如 myapp-8823"></label>'
            . '<label class="field"><span>下载页命令安装（软路由一键安装命令，留空=自动生成）</span>'
            . '<textarea name="install_cmd" placeholder="curl -fsSL https://…/install.sh | sh"'
            . ' style="min-height:64px">'
            . htmlspecialchars((string) $this->getConfig('install_cmd', ''), ENT_QUOTES)
            . '</textarea></label>'
            . '<div class="bar"><button class="ghost" type="submit">保存设置</button></div>'
            . '</form></details>'
            . '<details class="card" open><summary><span class="sum">发布一个版本</span>'
            . '<span class="cnt">当前 v' . self::VERSION . '</span></summary>'
            . '<form method="post" action="' . $this->actionPath('save') . $q . '">'
            . '<div class="bar">'
            . '<button class="primary" type="submit">保存并下发</button>'
            . '<button class="ghost" type="button" onclick="check()">检测更新（下载到服务器）</button>'
            . '<button class="ghost" type="button" onclick="meta()">只取版本信息（不下载）</button>'
            . '</div>'
            . '<div class="prog" id="prog"><div class="progtrack"><i class="progfill" id="progfill"></i></div>'
            . '<div class="progtext"><span id="progmsg"></span><span id="progpct"></span></div></div>'
            . '<div class="tip" id="tip"></div>'
            . '<label class="field"><span>版本哈希（7 位提交短哈希）</span>'
            . '<input name="version" value="' . $version . '" placeholder="a033522"></label>'
            . '<label class="field"><span>发布时间（北京时间，留空=现在）</span>'
            . '<input name="published_at" value="' . $published . '" placeholder="2026-12-20 03:06"'
            . ' oninput="pubLocal()"></label>'
            . '<div class="tip" id="publocal"></div>'
            . '<label class="field"><span>更新说明（一行一条，客户端按行展示）</span>'
            . '<textarea name="notes" placeholder="修复首页延迟不跟随测速&#10;新增版本与更新页面">' . $notes . '</textarea></label>'
            . '<details class="card"><summary><span class="sum">各平台下载地址</span>'
            . '<span class="cnt">' . count($platforms) . ' 项</span></summary>'
            . '<div class="tip">留空则自动用 GitHub 对应的包。</div>'
            . $inputs
            . '</details>'
            . '</form></details>'
            . '<details class="card"><summary><span class="sum">已发布的版本</span>'
            . '<span class="cnt">' . count($releases) . ' 个</span></summary>'
            . '<div class="scroll"><table>' . $rows . '</table></div></details>'
            . '<details class="card"><summary><span class="sum">服务器上的安装包</span>'
            . '<span class="cnt">' . count($mirrorFilesCache) . ' 个</span></summary>'
            . '<form method="post" action="' . $this->actionPath('mirror') . $q . '">'
            . '<div class="tip">这些是「检测更新」拉到这台服务器的包，客户端只会下载这里有的文件。'
            . '删掉后对应版本就不会再被客户端下载到。</div>'
            . '<div class="tip">目录 ' . htmlspecialchars($diag['dir'], ENT_QUOTES)
            . ' ｜ PHP 用户 ' . htmlspecialchars($diag['php_user'], ENT_QUOTES)
            . ' ｜ 目录' . ($diag['dir_writable'] ? '可写' : '不可写（删除会失败，需要 chown）')
            . '</div>'
            . $mirrorBanner
            . '<div class="bar" style="margin:0 0 10px">'
            . '<button class="danger" type="submit" onclick="return needPick()">删除所选</button>'
            . '<button class="ghost" type="button" onclick="pickAll()">全选</button>'
            . '<button class="ghost" type="button" onclick="pickNone()">全不选</button>'
            . '<span class="tip" id="pickcount" style="margin:8px 0 0">已选 0 个</span>'
            . '</div>'
            . '<div class="scroll"><table id="mirror-table"><tr><th style="width:34px">'
            . '<input type="checkbox" id="pickall" onchange="toggleAll(this.checked)"></th>'
            . '<th>文件</th><th>时间</th><th>大小</th><th>状态</th><th></th></tr>'
            . $mirrorRows . '</table></div>'
            . '</form></details>'
            . '<details class="card"><summary><span class="sum">地址与口令</span></summary><table>'
            . '<tr><td class="v">版本号</td><td class="mono">v' . self::VERSION . '</td></tr>'
            . '<tr><td class="v">发布页</td><td class="mono">'
            . htmlspecialchars($origin . '/APP', ENT_QUOTES) . '</td></tr>'
            . '<tr><td class="v">下载域名</td><td class="mono">'
            . htmlspecialchars($this->publicBase(), ENT_QUOTES) . '</td></tr>'
            . '<tr><td class="v">口令</td><td class="mono">'
            . htmlspecialchars($this->adminToken(), ENT_QUOTES) . '</td></tr>'
            . '</table></details>'
            . '</div><script>'
            . 'const q=' . json_encode($q) . ';'
            . 'function picks(){return Array.prototype.slice.call(document.querySelectorAll(".pick"))}'
            . 'function pickCount(){var n=picks().filter(function(c){return c.checked}).length;'
            . 'var el=document.getElementById("pickcount");if(el)el.textContent="已选 "+n+" 个";'
            . 'var all=document.getElementById("pickall");if(all)all.checked=n>0&&n===picks().length;return n}'
            . 'function toggleAll(on){picks().forEach(function(c){c.checked=on});pickCount()}'
            . 'function pickAll(){toggleAll(true)}'
            . 'function pickNone(){toggleAll(false)}'
            . 'function needPick(){if(picks().filter(function(c){return c.checked}).length===0){'
            . 'document.getElementById("pickcount").textContent="先在左边勾要删的包";return false}'
            . 'var n=picks().filter(function(c){return c.checked}).length;return true}'
            . 'function tip(t){document.getElementById("tip").textContent=t}'
            . 'function localize(){document.querySelectorAll("[data-utc]").forEach(function(el){'
            . 'const raw=el.getAttribute("data-utc");if(!raw)return;'
            . 'const d=new Date(raw);if(isNaN(d.getTime()))return;'
            . 'el.textContent=d.toLocaleString("zh-CN",{hour12:false,year:"numeric",month:"2-digit",'
            . 'day:"2-digit",hour:"2-digit",minute:"2-digit"});});}'
            . 'localize();'
            . 'function pubLocal(){const el=document.querySelector("[name=published_at]");'
            . 'const t=document.getElementById("publocal");if(!el||!t)return;'
            . 'const raw=(el.value||"").trim().replace(" ","T");'
            . 'const d=new Date(raw);'
            . 'if(isNaN(d.getTime())){t.textContent="";return}'
            . 'const p=function(n){return (n<10?"0":"")+n};'
            . 't.textContent="存库换算成 UTC："+d.getUTCFullYear()+"-"+p(d.getUTCMonth()+1)+"-"+p(d.getUTCDate())'
            . '+" "+p(d.getUTCHours())+":"+p(d.getUTCMinutes());}'
            . 'pubLocal();'
            . 'function setProg(p,msg){const box=document.getElementById("prog");'
            . 'box.classList.add("on");'
            . 'document.getElementById("progfill").style.width=Math.max(2,Math.min(100,p))+"%";'
            . 'document.getElementById("progpct").textContent=Math.round(p)+"%";'
            . 'if(msg)document.getElementById("progmsg").textContent=msg;}'
            . 'let polling=false;'
            . 'async function watch(){if(polling)return;polling=true;'
            . 'while(polling){try{const r=await fetch("' . $this->actionPath('progress') . '"+q,{cache:"no-store"});'
            . 'const j=await r.json();const d=j.data||{};'
            . 'setProg(d.percent||0,d.message||"");'
            . 'if(d.running===false&&d.percent>=100){polling=false;break;}}catch(e){}'
            . 'await new Promise(function(r){setTimeout(r,700)});}}'
            . 'function fill(l){if(!l)return;'
            . 'if(l.version){document.querySelector("[name=version]").value=l.version;'
            . 'document.querySelector("[name=published_at]").value=l.published_at||"";'
            . 'pubLocal();'
            . 'document.querySelector("[name=notes]").value=l.notes||"";}'
            . 'const files=(l.downloads||{});for(const k in files){'
            . 'const el=document.querySelector("[name=\'files["+k+"]\']");if(el){el.value=files[k];}}}'
            . 'async function meta(){tip("正在检测 GitHub…");'
            . 'try{const r=await fetch("' . $this->actionPath('sync') . '"+q);'
            . 'const j=await r.json();const d=j.data||{};fill(d.latest);'
            . 'tip("检测到最新构建 "+((d.latest&&d.latest.version)||"（无）"));}catch(e){tip("检测失败: "+e)}}'
            . 'async function check(){tip("正在检测并下载包到服务器，大文件可能要一两分钟…");'
            . 'setProg(2,"正在读取 GitHub Release 列表…");watch();'
            . 'try{const r=await fetch("' . $this->actionPath('check') . '"+q,{method:"POST"});'
            . 'const j=await r.json();const d=j.data||{};'
            . 'if(j.code!==200){polling=false;tip("检测失败: "+(j.message||""));'
            . 'setProg(100,"检测失败");return}'
            . 'polling=false;setProg(100,"完成");'
            . 'fill({version:d.build,published_at:d.published_at,notes:d.notes,downloads:d.files});'
            . 'tip("已检测到 "+d.build+"，服务器已缓存 "+((d.mirrored||[]).length)+" 个包"'
            . '+(((d.failed||[]).length)?"，失败: "+d.failed.join(", "):"")+"\\n目录: "+(d.dir||""));'
            . 'setTimeout(function(){location.reload()},1500);'
            . '}catch(e){polling=false;setProg(100,"检测失败");tip("检测失败: "+e)}}'
            . '</script></body></html>';

        return response($html, 200)->header('Content-Type', 'text/html; charset=utf-8');
    }

    /** 口令页：没有口令时用来设置，有口令时用来登录 */
    private function renderLogin(string $error = '', bool $setup = false)
    {
        $errors = [
            '1' => '口令不对，再试一次',
            '2' => '口令至少 8 位',
            '3' => '写入失败：storage 目录没有写权限',
        ];
        $errText = $errors[$error] ?? '';
        $title = $setup ? '设置进入口令' : '输入口令';
        $sub = $setup
            ? '这个页面还没有口令。设一个（至少 8 位），以后就用它进入。'
            : '输入发布页口令，这台设备会记住 30 天';
        $placeholder = $setup ? '设一个至少 8 位的口令' : '你的发布页口令';
        $button = $setup ? '设置并进入' : '进入发布页';

        $html = '<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">'
            . '<meta name="viewport" content="width=device-width,initial-scale=1">'
            . '<title>XBONE 更新发布</title><style>'
            . 'body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;'
            . 'background:#080D20;color:#E8ECF8;font:14px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"PingFang SC",sans-serif}'
            . '.box{width:min(380px,88vw);background:#1A1F36;border:1px solid rgba(255,255,255,.07);'
            . 'border-radius:18px;padding:24px}'
            . 'h1{font-size:18px;margin:0 0 6px}.sub{color:#8E9AB8;font-size:12.5px;margin-bottom:16px}'
            . 'input{width:100%;box-sizing:border-box;background:rgba(255,255,255,.04);'
            . 'border:1px solid rgba(255,255,255,.08);border-radius:10px;color:#E8ECF8;'
            . 'padding:11px 12px;font:14px/1.5 inherit;outline:none;margin-bottom:12px}'
            . 'button{width:100%;cursor:pointer;border:0;border-radius:10px;padding:11px;font-size:13px;'
            . 'font-weight:600;background:linear-gradient(90deg,#596DEB,#4A3FC8);color:#fff}'
            . '.err{color:#FF9B9B;font-size:12px;margin-bottom:10px}'
            . '</style></head><body><div class="box">'
            . '<h1>XBONE 更新发布</h1>'
            . '<div class="sub">' . htmlspecialchars($sub, ENT_QUOTES) . '</div>'
            . ($errText !== '' ? '<div class="err">' . htmlspecialchars($errText, ENT_QUOTES) . '</div>' : '')
            . '<form method="post" action="' . htmlspecialchars($this->actionPath('login'), ENT_QUOTES) . '">'
            . '<input name="token" type="password" placeholder="' . htmlspecialchars($placeholder, ENT_QUOTES) . '" autofocus>'
            . '<button type="submit">' . htmlspecialchars($button, ENT_QUOTES) . '</button>'
            . '</form></div></body></html>';
        return response($html, 200)->header('Content-Type', 'text/html; charset=utf-8');
    }


    /** 页面里保存仓库/加速/Token（不依赖面板配置） */
    public function adminSettings(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response('forbidden', 403);
        }
        $data = $this->loadSettings();
        $newToken = trim((string) $request->input('new_token', ''));
        if (strlen($newToken) >= 6) {
            @file_put_contents($this->mirrorDir() . '/.admin_token', $newToken . "\n", LOCK_EX);
            @chmod($this->mirrorDir() . '/.admin_token', 0600);
        }
        foreach (['repo', 'release_tag', 'proxy_prefix', 'github_token', 'public_url', 'install_cmd'] as $key) {
            if ($request->has($key)) {
                $data[$key] = trim((string) $request->input($key));
            }
        }
        $this->saveSettings($data);
        self::$cfgCache = [];
        return redirect($this->pagePath() . '?s=1');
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
        $published = $this->fromLocalInput((string) $request->input('published_at', ''));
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
        if (!empty($files)) {
            $missing = [];
            $okFile = false;
            foreach ($files as $v) {
                $base = basename(parse_url($v, PHP_URL_PATH) ?: '');
                if ($base === '') {
                    continue;
                }
                if (is_file($this->mirrorDir() . '/' . $base)) {
                    $okFile = true;
                } else {
                    $missing[] = $base;
                }
            }
            if (!$okFile) {
                return response()->json([
                    'code' => 422,
                    'message' => '包还没同步到服务器，先点「检测更新」把包拉下来：' . implode(', ', $missing),
                ], 422);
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
        $this->cacheForget();
        if (!$ok) {
            return response('保存失败，检查 storage 目录权限', 500);
        }
        $token = (string) $request->query('token', '');
        $back = $this->pagePath();
        if ($token !== '') {
            $back .= '?token=' . rawurlencode($token);
        }
        return redirect($back);
    }

    public function adminSync(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response()->json(['code' => 403, 'message' => 'forbidden']);
        }
        try {
            $this->cacheForget();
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
            $this->progressWrite(2, '正在读取 GitHub Release 列表…');
            $this->cacheForget();
            $release = $this->fetchRelease();
            $build = '';
            $panelBuild = '';
            $latestTs = 0;
            $panelTs = 0;
            // 客户端与软路由面板是两条独立的构建线（哈希不同），各取各的最新
            foreach (($release['assets'] ?? []) as $asset) {
                $name = (string) ($asset['name'] ?? '');
                if (!preg_match('/^(XBONE|xbone-panel)-([0-9a-fA-F]{6,40})-/i', $name, $m0)) {
                    continue;
                }
                $ts = strtotime(
                    (string) ($asset['updated_at'] ?? $asset['created_at'] ?? '')
                ) ?: 0;
                if (strcasecmp($m0[1], 'XBONE') === 0) {
                    if ($ts >= $latestTs) {
                        $latestTs = $ts;
                        $build = strtolower($m0[2]);
                    }
                } else {
                    if ($ts >= $panelTs) {
                        $panelTs = $ts;
                        $panelBuild = strtolower($m0[2]);
                    }
                }
            }
            if ($build === '' && $panelBuild === '') {
                $this->progressFail('Release 里没有形如 XBONE-<hash>-<os>-<arch> 的包');
                return response()->json([
                    'code' => 404,
                    'message' => 'Release 里没有形如 XBONE-<hash>-<os>-<arch> 的包',
                    'data' => null,
                ]);
            }

            // 先收齐这一版要下载的包，才能算出整体进度
            $targets = [];
            foreach (($release['assets'] ?? []) as $asset) {
                $name = (string) ($asset['name'] ?? '');
                // 软路由面板：xbone-panel-<hash>-router-<arch>.ipk，跟着同一批构建一起镜像
                if (preg_match('/^xbone-panel-([0-9a-fA-F]{6,40})-router-([a-z0-9]+)\.ipk$/i', $name, $mp)) {
                    if (strtolower($mp[1]) !== $panelBuild) {
                        continue;
                    }
                    $url = (string) ($asset['browser_download_url'] ?? '');
                    if ($url === '') {
                        continue;
                    }
                    $targets[] = [
                        'name' => $name,
                        'url' => $url,
                        'size' => (int) ($asset['size'] ?? 0),
                        // 软路由按架构各一个输入框
                        'key' => 'router-' . strtolower($mp[2]),
                        'arch' => strtolower($mp[2]),
                    ];
                    continue;
                }
                // 软路由裸二进制：xbone-panel-<hash>-linux-<arch>（无扩展名）。
                // 终端里跑 install.sh 拉的就是它，必须一起镜像，否则脚本只能回退
                // 直连 GitHub —— 国内路由器连不上，就会表现为「更新一直停在老版本」。
                if (preg_match('/^xbone-panel-([0-9a-fA-F]{6,40})-linux-([a-z0-9]+)$/i', $name, $ml)) {
                    if (strtolower($ml[1]) !== $panelBuild) {
                        continue;
                    }
                    $url = (string) ($asset['browser_download_url'] ?? '');
                    if ($url === '') {
                        continue;
                    }
                    $targets[] = [
                        'name' => $name,
                        'url' => $url,
                        'size' => (int) ($asset['size'] ?? 0),
                        'key' => 'panel-linux-' . strtolower($ml[2]),
                        'arch' => strtolower($ml[2]),
                    ];
                    continue;
                }
                // 一键安装脚本：不区分构建，始终镜像最新一份，供下载页命令直接指向本站
                if ($name === 'install.sh') {
                    $url = (string) ($asset['browser_download_url'] ?? '');
                    if ($url !== '') {
                        $targets[] = [
                            'name' => 'install.sh',
                            'url' => $url,
                            'size' => (int) ($asset['size'] ?? 0),
                            'key' => 'install-script',
                        ];
                    }
                    continue;
                }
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
                $url = (string) ($asset['browser_download_url'] ?? '');
                if ($url === '') {
                    continue;
                }
                $targets[] = [
                    'name' => $name,
                    'url' => $url,
                    'size' => (int) ($asset['size'] ?? 0),
                    'key' => $this->fileKey($name),
                ];
            }

            // 面板包和安装脚本排最前面：它们体积小、又是「软路由更新」最要紧的一环。
            // 整批 400MB 中途超时/被掐的时候，先保证这两个落地，不然页面上看不到、
            // 路由器跑脚本也拿不到。
            usort($targets, function ($a, $b) {
                $rank = static function (array $t): int {
                    $n = (string) ($t['name'] ?? '');
                    if (str_starts_with($n, 'xbone-panel-')) {
                        return 0;
                    }
                    if ($n === 'install.sh') {
                        return 1;
                    }
                    return 2;
                };
                return $rank($a) <=> $rank($b);
            });

            // 以最近一条发布记录的地址为基础，本次能下到的再覆盖，
            // 避免某次只同步到面板包时把客户端各平台的地址整段清空
            $files = [];
            foreach ($this->loadAdminReleases() as $item) {
                if (is_array($item) && !empty($item['files']) && is_array($item['files'])) {
                    $files = (array) $item['files'];
                    break;
                }
            }
            $mirrored = [];
            $failed = [];
            $count = max(1, count($targets));
            foreach ($targets as $index => $target) {
                $base = 6 + (int) floor(88 * $index / $count);
                $span = (int) ceil(88 / $count);
                $this->progressSpan = [$base, max(1, $span)];
                $this->progressWrite($base, '准备下载 ' . $target['name']);
                if ($this->cacheAsset($target['name'], $target['url'], $target['size'], $target['name'])) {
                    $mirrored[] = $target['name'];
                } else {
                    $failed[] = $target['name'];
                }
                $files[$target['key']] = $this->downloadUrlFor($target['name']);
            }
            $this->progressSpan = null;
            $this->progressWrite(95, '下载完成，正在写入发布记录…');

            if ($build === '') {
                $build = $panelBuild;
                $latestTs = $panelTs;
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
            // 时间取「这个包」的构建时间；Release 的 published_at 是首次发布那条的时间，会串版本
            $publishedAt = $latestTs > 0 ? gmdate('c', $latestTs) : '';
            if ($publishedAt === '') {
                $publishedAt = (string) ($release['published_at'] ?? '');
            }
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
            $this->cacheForget();
            $this->progressWrite(100, '完成：' . $build . ' 已发布', false);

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
            $this->progressFail('检测失败：' . $e->getMessage());
            return response()->json(['code' => 500, 'message' => $e->getMessage(), 'data' => null]);
        }
    }

    /**
     * 按 os/arch 过滤清单：
     * - 只把「有你这个平台包」的版本当最新
     * - 某个平台这版没出包时，回一个“就是你当前版本”的清单，客户端显示已是最新，而不是报错
     */
    private function filterForPlatform(array $data, string $os, string $arch, string $build, string $builtAt): array
    {
        if ($os === '') {
            return $data;
        }
        $key = $arch !== '' ? $os . '-' . $arch : $os;
        $osKey = $os . '-';

        // 每个包文件名里都带自己的构建哈希（XBONE-<hash>-… / xbone-panel-<hash>-…）。
        // 版本号只按「这个平台自己的包」判定：绝不把别的平台的批次号拿来冒充，
        // 否则只构建了安卓，桌面端也会跟着被提示更新。
        $nameHash = function (string $url): string {
            $name = basename((string) (parse_url($url, PHP_URL_PATH) ?: ''));
            if (preg_match('/^(?:XBONE|xbone-panel)-([0-9a-fA-F]{6,40})-/i', $name, $m)) {
                return strtolower($m[1]);
            }
            return '';
        };

        $platformFiles = function (array $entry) use ($key, $osKey, $os): array {
            $out = [];
            foreach ((array) ($entry['downloads'] ?? []) as $k => $v) {
                $k = strtolower((string) $k);
                $isPanel = str_starts_with($k, 'panel-');
                if ($os === 'panel') {
                    if (!$isPanel) {
                        continue;
                    }
                } else {
                    if ($isPanel) {
                        continue; // 面板包不下发给普通客户端
                    }
                    if (!str_starts_with($k, $key) && !str_starts_with($k, $osKey)) {
                        continue;
                    }
                }
                $out[$k] = (string) $v;
            }
            return $out;
        };

        $history = [];
        $latest = null;
        $latestTs = -1;
        foreach ((array) ($data['history'] ?? []) as $entry) {
            if (!is_array($entry)) {
                continue;
            }
            $files = $platformFiles($entry);
            if (empty($files)) {
                continue;
            }
            $entry['downloads'] = $files;

            $hash = '';
            foreach ($files as $url) {
                $hash = $nameHash($url);
                if ($hash !== '') {
                    break;
                }
            }
            if ($hash !== '') {
                $entry['build'] = $hash;
                $entry['version'] = $hash;
            }

            $ts = strtotime((string) ($entry['published_at'] ?? '')) ?: 0;
            if (!empty($entry['available']) && $ts > $latestTs) {
                $latestTs = $ts;
                $latest = $entry;
            }
            $history[] = $entry;
        }

        $data['history'] = $history;
        $data['platform'] = $key;

        if ($latest === null) {
            $latest = $history[0] ?? null;
        }
        if ($latest === null) {
            // 这个平台还没有对应包
            $data['latest'] = [
                'version' => $build !== '' ? $build : '',
                'build' => $build,
                'published_at' => $builtAt !== '' ? $builtAt : null,
                'notes' => '',
                'size' => null,
                'sha256' => null,
                'downloads' => [],
                'is_latest' => true,
            ];
            $data['no_platform_build'] = true;
            $data['download_url'] = null;
            return $data;
        }

        $data['latest'] = $latest;
        $url = null;
        foreach ((array) ($latest['downloads'] ?? []) as $v) {
            $url = (string) $v;
            break;
        }
        $data['download_url'] = $url;
        return $data;
    }

    /** 服务器上已下载的安装包列表（给后台页面用） */
    public function mirrorList(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response()->json(['code' => 403, 'message' => 'forbidden']);
        }
        return response()->json(['code' => 200, 'data' => ['files' => $this->mirrorFiles()]]);
    }

    /** 删除镜像包：支持单个（single）或批量（names[]），只接受文件名，不接受路径 */
    public function mirrorDelete(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response()->json(['code' => 403, 'message' => 'forbidden'], 403);
        }
        return $this->doDelete($request);
    }

    private function doDelete(Request $request)
    {
        // 单行「删除」按钮带 single，优先只删这一个
        $single = trim((string) $request->input('single', ''));
        if ($single !== '') {
            $list = [$single];
        } else {
            $raw = $request->input('names', []);
            $list = is_array($raw) ? $raw : [$raw];
        }
        $deleted = [];
        $failed = [];
        foreach ($list as $item) {
            $name = basename(str_replace('\\', '/', trim((string) $item)));
            if ($name === '' || !preg_match('/^[A-Za-z0-9._-]{3,160}$/', $name)) {
                $failed[] = ['name' => (string) $item, 'reason' => '文件名不合法'];
                continue;
            }
            $path = $this->mirrorDir() . '/' . $name;
            if (!is_file($path)) {
                $failed[] = ['name' => $name, 'reason' => '文件不存在'];
                continue;
            }
            if (@unlink($path)) {
                $deleted[] = $name;
                continue;
            }
            @chmod($path, 0666);
            if (@unlink($path)) {
                $deleted[] = $name;
                continue;
            }
            $failed[] = ['name' => $name, 'reason' => $this->deleteError($path)];
        }
        if (!empty($deleted)) {
            $this->cacheForget();
        }
        if ($request->expectsJson()) {
            return response()->json([
                'code' => 200,
                'data' => ['deleted' => $deleted, 'failed' => $failed, 'files' => $this->mirrorFiles()],
            ]);
        }
        $tk = trim((string) $request->query('token', ''));
        if ($tk === '') {
            $tk = trim((string) $request->input('token', ''));
        }
        $url = $this->pagePath();
        $url .= '?del=' . count($deleted) . '&delf=' . count($failed);
        if ($tk !== '') {
            $url .= '&token=' . rawurlencode($tk);
        }
        if (!empty($failed)) {
            $url .= '&why=' . rawurlencode($failed[0]['reason']);
        }
        return redirect($url);
    }

    /** 当前 PHP 进程的运行用户 */
    private function phpUser(): string
    {
        if (function_exists('posix_geteuid') && function_exists('posix_getpwuid')) {
            $u = @posix_getpwuid(posix_geteuid());
            if (is_array($u) && isset($u['name'])) {
                return (string) $u['name'];
            }
        }
        return (string) get_current_user();
    }

    /** 目录诊断：路径、PHP 用户、是否可写 */
    private function dirDiag(): array
    {
        $dir = $this->mirrorDir();
        return [
            'dir' => $dir,
            'php_user' => $this->phpUser(),
            'dir_writable' => is_writable($dir),
        ];
    }

    /** 删除失败的具体原因（属主 / PHP 用户 / 目录可写） */
    private function deleteError(string $path): string
    {
        $err = (string) (error_get_last()['message'] ?? '');
        $owner = @fileowner($path);
        $ownerName = $owner !== false && function_exists('posix_getpwuid')
            ? (posix_getpwuid($owner)['name'] ?? (string) $owner)
            : (string) $owner;
        $perm = @substr(sprintf('%o', @fileperms($path)), -4);
        return trim(($err !== '' ? $err . '；' : '')
            . '文件属主 ' . $ownerName . ' 权限 ' . $perm
            . '，PHP 用户 ' . $this->phpUser()
            . ($this->phpUser() === 'root' ? '（root 也删不掉说明文件系统只读或被杀软锁定）' : '（需要该用户对目录有写权限）'));
    }

    /** 镜像目录里的包：名字、大小、时间、是否还被某个已发布版本引用 */
    private function mirrorFiles(): array
    {
        $out = [];
        $used = [];
        foreach ($this->loadAdminReleases() as $item) {
            foreach ((array) ($item['files'] ?? []) as $v) {
                $b = basename(parse_url((string) $v, PHP_URL_PATH) ?: '');
                if ($b !== '') {
                    $used[$b] = true;
                }
            }
        }
        $candidates = array_merge(
            glob($this->mirrorDir() . '/XBONE-*') ?: [],
            glob($this->mirrorDir() . '/xbone-panel-*') ?: []
        );
        foreach ($candidates as $file) {
            if (!is_file($file)) {
                continue;
            }
            $base = basename($file);
            // 只列真正的安装包，.lock / .part 这些内部文件不显示也不能删
            $isClient = (bool) preg_match(
                '/^XBONE-[0-9a-fA-F]{7,40}-.+\.(apk|exe|zip|dmg|deb|rpm|AppImage|ipk|msi)$/i',
                $base
            );
            $isPanel = (bool) preg_match(
                '/^xbone-panel-[0-9a-fA-F]{6,40}-(router-[a-z0-9]+\.ipk|linux-[a-z0-9]+)$/',
                $base
            );
            if (!$isClient && !$isPanel) {
                continue;
            }
            $ver = '';
            if (preg_match('/^XBONE-([0-9a-fA-F]{7,40})-/', $base, $m)) {
                $ver = strtolower($m[1]);
            } elseif (preg_match('/^xbone-panel-([0-9a-fA-F]{6,40})-/', $base, $m)) {
                $ver = strtolower($m[1]);
            }
            $out[] = [
                'name' => $base,
                'size' => (int) @filesize($file),
                'mtime' => gmdate('c', (int) @filemtime($file)),
                'version' => $ver,
                'platform' => $isPanel ? 'router' : '',
                'used' => isset($used[$base]),
                'writable' => is_writable($file),
            ];
        }
        usort($out, function ($a, $b) {
            return strcmp($b['mtime'], $a['mtime']);
        });
        return $out;
    }

    public function adminMirror(Request $request)
    {
        if (!$this->adminAuthorized($request)) {
            return response()->json(['code' => 403, 'message' => 'forbidden']);
        }
        // 同一个地址兼容删除：带 names[]/single 就是删包，否则才是拉包
        // （老版本插件升级后新路由可能没进缓存，这条老路由一定在）
        if ($request->input('names') !== null || trim((string) $request->input('single', '')) !== '') {
            return $this->doDelete($request);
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
        $cached = $this->cacheGet(self::CACHE_KEY);
        if (is_array($cached)) {
            return $cached;
        }
        // 没有缓存时只用后台手动检测留下的记录 + 服务器上已有的包，绝不主动访问 GitHub
        $scan = $this->scanMirror();
        $base = [
            'latest' => null,
            'history' => [],
            'assets' => [],
            'download_url' => $scan['downloads']['android-arm64'] ?? null,
        ];
        $data = $this->mergeAdminReleases($base, $scan['downloads']);
        if (empty($data['history']) && $scan['build'] !== '') {
            $data['latest'] = [
                'version' => $scan['build'],
                'build' => $scan['build'],
                'published_at' => $scan['mtime'],
                'notes' => '',
                'size' => $scan['size'],
                'sha256' => null,
                'downloads' => $scan['downloads'],
                'is_latest' => true,
            ];
            $data['history'] = [$data['latest']];
            $data['download_url'] = $scan['downloads']['android-arm64'] ?? null;
        }
        if (empty($data['history']) && empty($data['latest'])) {
            // 空清单不要缓存，否则 120 秒内所有客户端都会拿到“什么都没有”
            return $data;
        }
        $this->cachePut(self::CACHE_KEY, $data, 120);
        $this->cachePut(self::BACKUP_KEY, $data, 86400);
        return $data;
    }

    /** 扫描服务器上已缓存的包，按最新构建整理出下载地址 */
    private function scanMirror(): array
    {
        $downloads = [];
        $size = 0;
        $build = '';
        $mtime = '';
        foreach (glob($this->mirrorDir() . '/XBONE-*') ?: [] as $file) {
            $base = basename($file);
            if (!preg_match(
                '/^XBONE-([0-9a-fA-F]{7,40})-([a-z0-9]+)-([A-Za-z0-9._-]+?)\.'
                . '(apk|exe|zip|deb|rpm|AppImage|dmg|ipk)$/',
                $base,
                $m
            )) {
                continue;
            }
            $hash = strtolower($m[1]);
            if ($build === '') {
                $build = $hash;
                $mtime = gmdate('c', (int) @filemtime($file));
            }
            if ($hash !== $build) {
                continue;
            }
            $key = strtolower($m[2]) . '-' . $this->normArch($m[3]);
            $ext = strtolower($m[4]);
            $rank = ['exe' => 0, 'apk' => 0, 'dmg' => 1, 'deb' => 1, 'appimage' => 2, 'rpm' => 3, 'zip' => 4];
            $prev = $downloads[$key] ?? null;
            $prevRank = 9;
            if (is_array($prev)) {
                $prevRank = $rank[$prev['ext']] ?? 5;
            }
            if (!is_array($prev) || ($rank[$ext] ?? 5) < $prevRank) {
                $downloads[$key] = [
                    'url' => $this->downloadUrlFor($base),
                    'ext' => $ext,
                ];
            }
            $size = max($size, (int) @filesize($file));
        }
        foreach ($downloads as $k => $v) {
            if (is_array($v)) {
                $downloads[$k] = $v['url'];
            }
        }
        return [
            'build' => $build,
            'downloads' => $downloads,
            'size' => $size > 0 ? $size : null,
            'mtime' => $mtime,
        ];
    }

    private function compose(): array
    {
        $release = $this->fetchRelease();
        $commit = $this->safeCommits();

        $assetsByBuild = [];
        $downloads = [];
        $sizes = [];
        $digests = [];
        $times = [];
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
            $downloads[$platform . '-' . $this->normArch($arch)] = $this->downloadUrlFor($name);
            $sizes[$build] = max($sizes[$build] ?? 0, (int) ($asset['size'] ?? 0));
            $assetTs = strtotime((string) ($asset['updated_at'] ?? $asset['created_at'] ?? '')) ?: 0;
            if ($assetTs > ($times[$build] ?? 0)) {
                $times[$build] = $assetTs;
            }
            $digest = (string) ($asset['digest'] ?? '');
            if (str_starts_with($digest, 'sha256:')) {
                $digests[$build] = substr($digest, 7);
            }
        }

        $latestBuild = '';
        $latestTs = 0;
        foreach (($release['assets'] ?? []) as $asset) {
            $name = (string) ($asset['name'] ?? '');
            if (!preg_match('/^XBONE-([0-9a-fA-F]{7,40})-/i', $name, $m)) {
                continue;
            }
            $ts = strtotime((string) ($asset['updated_at'] ?? $asset['created_at'] ?? '')) ?: 0;
            $hash = strtolower($m[1]);
            if ($ts >= $latestTs) {
                $latestTs = $ts;
                $latestBuild = $hash;
            }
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
                'published_at' => !empty($times[$latestBuild])
                    ? gmdate('c', $times[$latestBuild])
                    : (string) ($release['published_at'] ?? ''),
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
            CURLOPT_TIMEOUT => 8,
            CURLOPT_CONNECTTIMEOUT => 3,
            CURLOPT_NOSIGNAL => true,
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

}
