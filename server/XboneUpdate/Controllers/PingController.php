<?php

namespace Plugin\XboneUpdate\Controllers;

use Illuminate\Routing\Controller;

/**
 * 最小探针：不继承插件基类、不读配置、不碰网络、不写文件。
 * 用来判断「插件路由本身能不能正常返回」。
 */
class PingController extends Controller
{
    public function index()
    {
        return response()->json([
            'ok' => true,
            'base' => 'illuminate',
            'php' => PHP_VERSION,
            'sapi' => PHP_SAPI,
            'time' => date('c'),
            'ms' => (int) round(microtime(true) * 1000) % 100000,
        ]);
    }
}
