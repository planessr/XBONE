<?php

use Illuminate\Support\Facades\Route;
use Plugin\XboneUpdate\Controllers\PingController;
use Plugin\XboneUpdate\Controllers\UpdateController;

Route::group(['prefix' => 'api/v1/xbone/update'], function () {
    Route::get('/ping', [UpdateController::class, 'ping']);
    Route::get('/ping2', [PingController::class, 'index']);
    Route::get('/site', [UpdateController::class, 'site']);
    Route::get('/manifest', [UpdateController::class, 'manifest']);
    Route::get('/history', [UpdateController::class, 'history']);
    Route::get('/download/{name}', [UpdateController::class, 'download']);

    // 后台在线发布（token 保护，见插件配置 admin_token）
    Route::get('/admin', [UpdateController::class, 'admin']);
    Route::post('/admin/login', [UpdateController::class, 'adminLogin']);
    Route::post('/admin/save', [UpdateController::class, 'adminSave']);
    Route::post('/admin/check', [UpdateController::class, 'adminCheck']);
    Route::get('/admin/sync', [UpdateController::class, 'adminSync']);
    Route::post('/admin/mirror', [UpdateController::class, 'adminMirror']);
});
