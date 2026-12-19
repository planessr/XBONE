<?php

use Illuminate\Support\Facades\Route;
use Plugin\XboneUpdate\Controllers\UpdateController;

Route::group(['prefix' => 'api/v1/xbone/update'], function () {
    Route::get('/manifest', [UpdateController::class, 'manifest']);
    Route::get('/history', [UpdateController::class, 'history']);
    Route::get('/download/{name}', [UpdateController::class, 'download']);
});
