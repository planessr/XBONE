/// 管理员身份旁路状态。
///
/// 普通用户信息接口 `/api/v1/user/info` 若在响应里下发了角色字段
/// （如 `is_admin` / `staff` / `role`），由用户信息 API 解析后写入这里；
/// 客户端判定管理员时优先使用接口结果，接口未下发时再回退邮箱白名单。
///
/// 这里不改动 freezed 用户模型，仅做轻量静态旁路缓存。
class AdminStatus {
  AdminStatus._();

  /// 接口判定出的管理员身份：
  /// - `true`：接口明确判定为管理员；
  /// - `false`：接口明确判定为非管理员；
  /// - `null`：接口未下发可识别的角色字段（未知，需回退白名单）。
  static bool? isAdminFromApi;

  /// 最近一次用户信息响应 data 的字段名（探针，便于确认后端实际下发了哪些字段）。
  static List<String> rawDataKeys = const [];

  /// 登出 / 重新初始化时清空旁路状态。
  static void reset() {
    isAdminFromApi = null;
    rawDataKeys = const [];
  }
}
