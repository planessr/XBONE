<?php

namespace Plugin\XboneUpdate;

use App\Services\Plugin\AbstractPlugin;
use Illuminate\Support\Facades\Route;
use Plugin\XboneUpdate\Controllers\PingController;
use Plugin\XboneUpdate\Controllers\UpdateController;

class Plugin extends AbstractPlugin
{
    public function boot(): void
    {
        // 把更新接口地址暴露到公共配置里，客户端可自动发现（可选）
        $this->filter('guest_comm_config', function ($config) {
            $config['xbone_update_base'] = '/api/v1/xbone/update';
            $config['xbone_update_base_alt'] = '/api/v1/xbone-u';
            return $config;
        });

        // 备用路由组：不经过插件那套路由中间件，直接挂到 api 组上。
        // 面板插件路由如果因为中间件（在线校验、授权检查）卡住，这里不受影响。
        Route::get('/api/v1/xbone-u', function () {
            return redirect('/api/v1/xbone-u/admin');
        });
        Route::get('/api/v1/xbone/update', function () {
            return redirect('/api/v1/xbone/update/admin');
        });

        Route::group(['prefix' => 'api/v1/xbone-u'], function () {
            Route::get('/ping', [PingController::class, 'index']);
            Route::get('/manifest', [UpdateController::class, 'manifest']);
            Route::get('/history', [UpdateController::class, 'history']);
            Route::get('/download/{name}', [UpdateController::class, 'download']);
            Route::get('/admin', [UpdateController::class, 'admin']);
            Route::post('/admin/login', [UpdateController::class, 'adminLogin']);
            Route::post('/admin/save', [UpdateController::class, 'adminSave']);
            Route::post('/admin/check', [UpdateController::class, 'adminCheck']);
            Route::get('/admin/sync', [UpdateController::class, 'adminSync']);
            Route::post('/admin/mirror', [UpdateController::class, 'adminMirror']);
        });
    }
}
