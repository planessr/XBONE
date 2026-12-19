<?php

namespace Plugin\XboneUpdate;

use App\Services\Plugin\AbstractPlugin;

class Plugin extends AbstractPlugin
{
    public function boot(): void
    {
        // 把更新接口地址暴露到公共配置里，客户端可自动发现（可选）
        $this->filter('guest_comm_config', function ($config) {
            $config['xbone_update_base'] = '/api/v1/xbone/update';
            return $config;
        });
    }
}
