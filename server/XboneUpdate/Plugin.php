<?php

namespace Plugin\XboneUpdate;

use App\Services\Plugin\AbstractPlugin;
use Illuminate\Support\Facades\Route;
use Plugin\XboneUpdate\Controllers\PingController;
use Plugin\XboneUpdate\Controllers\UpdateController;

/**
 * XBONE 在线更新插件
 *
 * 插件本身只做两件事：把发布页挂到 /APP，把清单和下载接口挂出来。
 * 设置、检测、发布都在 /APP 页面里完成，面板配置不需要填任何东西。
 */
class Plugin extends AbstractPlugin
{
    public function boot(): void
    {
        // 客户端可自动发现的两个地址
        $this->filter('guest_comm_config', function ($config) {
            $config['xbone_update_base'] = '/api/v1/xbone/update';
            $config['xbone_update_base_alt'] = '/APP';
            return $config;
        });

        // 主入口：打开 /APP 就是发布页
        Route::get('/APP', [UpdateController::class, 'admin']);
        Route::post('/APP/login', [UpdateController::class, 'adminLogin']);
        Route::post('/APP/save', [UpdateController::class, 'adminSave']);
        Route::post('/APP/settings', [UpdateController::class, 'adminSettings']);
        Route::post('/APP/check', [UpdateController::class, 'adminCheck']);
        Route::get('/APP/sync', [UpdateController::class, 'adminSync']);
        Route::post('/APP/mirror', [UpdateController::class, 'adminMirror']);
        Route::get('/APP/mirror/list', [UpdateController::class, 'mirrorList']);
        Route::post('/APP/mirror/delete', [UpdateController::class, 'mirrorDelete']);
        Route::get('/APP/site', [UpdateController::class, 'site']);
        Route::get('/APP/manifest', [UpdateController::class, 'manifest']);
        Route::get('/APP/history', [UpdateController::class, 'history']);
        Route::get('/APP/download/{name}', [UpdateController::class, 'download']);
        Route::get('/APP/ping', [PingController::class, 'index']);
        Route::get('/APP/ver', [UpdateController::class, 'ver']);
        Route::get('/APP/progress', [UpdateController::class, 'progress']);
        Route::get('/APP/{key}', [UpdateController::class, 'adminKey'])
            ->where('key', '[A-Za-z0-9_-]{4,64}');

        // 小写入口，避免手机浏览器自动小写
        Route::get('/app', [UpdateController::class, 'admin']);
        Route::post('/app/login', [UpdateController::class, 'adminLogin']);
        Route::post('/app/save', [UpdateController::class, 'adminSave']);
        Route::post('/app/settings', [UpdateController::class, 'adminSettings']);
        Route::post('/app/check', [UpdateController::class, 'adminCheck']);
        Route::get('/app/sync', [UpdateController::class, 'adminSync']);
        Route::post('/app/mirror', [UpdateController::class, 'adminMirror']);
        Route::get('/app/mirror/list', [UpdateController::class, 'mirrorList']);
        Route::post('/app/mirror/delete', [UpdateController::class, 'mirrorDelete']);
        Route::get('/app/site', [UpdateController::class, 'site']);
        Route::get('/app/manifest', [UpdateController::class, 'manifest']);
        Route::get('/app/history', [UpdateController::class, 'history']);
        Route::get('/app/download/{name}', [UpdateController::class, 'download']);
        Route::get('/app/ping', [PingController::class, 'index']);
        Route::get('/app/ver', [UpdateController::class, 'ver']);
        Route::get('/app/progress', [UpdateController::class, 'progress']);
        Route::get('/app/{key}', [UpdateController::class, 'adminKey'])
            ->where('key', '[A-Za-z0-9_-]{4,64}');

        // 备用入口：面板插件路由或 /APP 出问题时可切到这套
        Route::group(['prefix' => 'api/v1/xbone-u'], function () {
            Route::get('/ping', [PingController::class, 'index']);
            Route::get('/ver', [UpdateController::class, 'ver']);
            Route::get('/progress', [UpdateController::class, 'progress']);
            Route::get('/site', [UpdateController::class, 'site']);
            Route::get('/manifest', [UpdateController::class, 'manifest']);
            Route::get('/history', [UpdateController::class, 'history']);
            Route::get('/download/{name}', [UpdateController::class, 'download']);
            Route::get('/admin', [UpdateController::class, 'admin']);
            Route::post('/admin/login', [UpdateController::class, 'adminLogin']);
            Route::post('/admin/save', [UpdateController::class, 'adminSave']);
            Route::post('/admin/settings', [UpdateController::class, 'adminSettings']);
            Route::post('/admin/check', [UpdateController::class, 'adminCheck']);
            Route::get('/admin/sync', [UpdateController::class, 'adminSync']);
            Route::post('/admin/mirror', [UpdateController::class, 'adminMirror']);
            Route::get('/admin/{key}', [UpdateController::class, 'adminKey'])
                ->where('key', '[A-Za-z0-9_-]{4,64}');
        });
    }
}
