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
        $release = $this->fetchRelease();
        $target = null;
        $asset = null;
        foreach (($release['assets'] ?? []) as $item) {
            if (($item['name'] ?? '') === $name) {
                $asset = $item;
                $target = $item['browser_download_url'] ?? null;
                break;
            }
        }
        if (!$target) {
            return response('asset not found', 404);
        }

        $mode = (string) $this->getConfig('download_mode', 'redirect');
        if ($mode === 'mirror') {
            $this->mirror($name, $target, isset($asset) ? (int) ($asset['size'] ?? 0) : 0, $request);
            return response('', 500);
        }
        if ($mode !== 'proxy') {
            $prefix = (string) $this->getConfig('proxy_prefix', '');
            $url = ($prefix !== '' ? rtrim($prefix, '/') . '/' : '') . $target;
            return redirect()->away($url, 302, [
                'Cache-Control' => 'no-store',
            ]);
        }

        return $this->stream($target, $name, $request);
    }

    private function stream(string $url, string $name, Request $request)
    {
        $headers = [
            'User-Agent: XBONE-Update-Plugin',
            'Accept: application/octet-stream',
        ];
        $range = $request->header('Range');
        if ($range) {
            $headers[] = 'Range: ' . $range;
        }

        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_FOLLOWLOCATION => true,
            CURLOPT_MAXREDIRS => 5,
            CURLOPT_HTTPHEADER => $headers,
            CURLOPT_TIMEOUT => 3600,
            CURLOPT_HEADER => false,
        ]);

        $begin = false;
        curl_setopt($ch, CURLOPT_HEADERFUNCTION, function ($ch, $line) use (&$begin, $name) {
            $trim = trim($line);
            if ($trim === '') {
                if ($begin) {
                    return strlen($line);
                }
                $begin = true;
                $code = curl_getinfo($ch, CURLINFO_RESPONSE_CODE) ?: 200;
                http_response_code($code === 206 ? 206 : 200);
                header('Content-Type: application/vnd.android.package-archive');
                header('Content-Disposition: attachment; filename="' . $name . '"');
                header('Accept-Ranges: bytes');
                header('X-Accel-Buffering: no');
                return strlen($line);
            }
            if (stripos($trim, 'content-length:') === 0 ||
                stripos($trim, 'content-range:') === 0) {
                header($trim);
            }
            return strlen($line);
        });
        curl_setopt($ch, CURLOPT_WRITEFUNCTION, function ($ch, $chunk) {
            echo $chunk;
            @ob_flush();
            flush();
            return strlen($chunk);
        });

        while (ob_get_level() > 0) {
            @ob_end_flush();
        }
        curl_exec($ch);
        curl_close($ch);
        exit;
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
            $downloads[$platform . '-' . $arch] = url(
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

        return [
            'latest' => $latest,
            'history' => $history,
            'assets' => $assetsByBuild,
            'download_url' => $downloads['android-arm64'] ?? null,
        ];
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
