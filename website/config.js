/* ============================================================
   XBONE 下载配置 —— 你只需要改这一个文件
   ------------------------------------------------------------
   把安装包地址填到对应引号里即可；留空（''）按钮会置灰，
   显示「敬请期待」，不会跳转到任何外部地址。
   ============================================================ */

window.XBONE_CONFIG = {

  /* ---------- 发布页接口（自动取最新版本，留空则只用下面的静态配置） ----------
     插件发布页会把「服务器上的安装包」汇总成这个 JSON；
     页面打开时先读它，成功就用接口里的版本号/更新说明/下载地址覆盖下面所有内容。 */
  api: 'https://gly.xbone.fyi/APP/site',


  /* ---------- 各平台下载链接 ---------- */
  links: {
    // iOS / iPadOS（暂无安装包，留空）
    ios: {
      url: ''
    },
    // Android：url 为 64 位主包；url32 为电视 / 老设备 32 位包，不需要可留空
    android: {
      url: 'https://gly.xbone.fyi/APP/download/XBONE-e3583b0-android-arm64-v8a.apk',
      url32: ''
    },
    // macOS：url 为 Apple 芯片（M 系列 / arm64）；urlIntel 为 Intel 芯片（amd64）版
    macos: {
      url: 'https://gly.xbone.fyi/APP/download/XBONE-e3583b0-macos-arm64.dmg',
      urlIntel: 'https://gly.xbone.fyi/APP/download/XBONE-e3583b0-macos-amd64.dmg'
    },
    // Windows：url 为常规安装版；urlArm 为 ARM 版；urlPortable 为便携版 zip
    windows: {
      url: 'https://gly.xbone.fyi/APP/download/XBONE-e3583b0-windows-amd64-setup.exe',
      urlArm: '',
      urlPortable: 'https://gly.xbone.fyi/APP/download/XBONE-e3583b0-windows-amd64-portable.zip'
    },
    // Linux 桌面：url 为 DEB 包；urlRpm 为 RPM 包；urlTar 为便携包（AppImage），不需要可留空
    'linux-desktop': {
      url: 'https://gly.xbone.fyi/APP/download/XBONE-e3583b0-linux-amd64.deb',
      urlRpm: '',
      urlTar: 'https://gly.xbone.fyi/APP/download/XBONE-e3583b0-linux-amd64.AppImage'
    },
    // 软路由（OpenWrt / iStoreOS / 梅林等固件包，暂无，留空）
    linux: {
      url: 'https://gly.xbone.fyi/APP/download/xbone-panel-e3583b0-router-arm64.ipk'
    }
  },

  /* ---------- 软路由命令安装（发布页接口会覆盖这里） ----------
     接口 /APP/site 返回 install.router.one_liner 时会用下发的命令，
     这里只是接口不通时的兜底。 */
  install: {
    router: 'curl -fsSL https://gly.xbone.fyi/APP/download/install.sh | XBONE_BASE=https://gly.xbone.fyi/APP/download sh'
  },

  /* ---------- 版本信息（不想显示就留空） ----------
     version   版本号，例如 '1.0.0'，留空则显示「即将上线」
     date      更新日期，格式 YYYY-MM-DD，留空则不显示日期
     changelog 更新说明，留空则不显示「更新说明」展开项 */
  info: {
    ios:             { version: '', date: '', changelog: '' },
    android:         { version: 'e3583b0', date: '2026-12-20', changelog: '' },
    macos:           { version: 'e3583b0', date: '2026-12-20', changelog: '' },
    windows:         { version: 'e3583b0', date: '2026-12-20', changelog: '' },
    'linux-desktop': { version: 'e3583b0', date: '2026-12-20', changelog: '' },
    linux:           { version: 'e3583b0', date: '2026-12-20', changelog: '' }
  }

};
