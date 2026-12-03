/// 兔兔加速 站点配置。
///
/// 站点地址在构建时通过 --dart-define=TUTU_SITE=https://你的域名 传入，
/// 也可以直接改下面的默认值。
const tutuSite = String.fromEnvironment(
  'TUTU_SITE',
  defaultValue: 'https://aaa.tutu11.xyz',
);

/// 登录接口路径（SSPanel 默认是 /auth/login）。
const tutuLoginPath = String.fromEnvironment(
  'TUTU_LOGIN_PATH',
  defaultValue: '/auth/login',
);

/// 用户中心页面路径，登录后从这里解析订阅链接。
const tutuUserPath = String.fromEnvironment(
  'TUTU_USER_PATH',
  defaultValue: '/user',
);

/// 追加在订阅链接上的参数。旧版 SSPanel 用 clash=1；
/// 新版 SSPanel-uim 的 /sub/<token>/clash 形式请设为空。
const tutuSubQuery = String.fromEnvironment(
  'TUTU_SUB_QUERY',
  defaultValue: 'clash=1',
);

String get tutuRegisterUrl => '$tutuSite/auth/register';
String get tutuResetUrl => '$tutuSite/password/reset';

/// 「续费」按钮打开的页面路径。旧版 SSPanel 是 /user/shop，新版多为 /user/product。
const tutuRenewPath = String.fromEnvironment(
  'TUTU_RENEW_PATH',
  defaultValue: '/user/shop',
);

/// 续费页面的完整地址（可以是和站点不同的域名）。留空则使用 站点地址 + tutuRenewPath。
/// 例：https://tutu12.com/user/shop
const tutuRenewFullUrl = String.fromEnvironment(
  'TUTU_RENEW_URL',
  defaultValue: 'https://tutu12.com',
);

String get tutuRenewUrl =>
    tutuRenewFullUrl.isNotEmpty ? tutuRenewFullUrl : '$tutuSite$tutuRenewPath';

/// Crisp 在线客服的 Website ID（Crisp 后台 → 设置 → 网站设置 → 安装代码里的 CRISP_WEBSITE_ID）。
const tutuCrispWebsiteId = String.fromEnvironment(
  'TUTU_CRISP_ID',
  defaultValue: 'ef774bdf-f732-4afa-be40-aa0f79aba025',
);

/// 客服页右上角是否保留「设置」入口（进入原来的「工具」页：语言、主题、进阶配置等）。
const tutuShowSettingsEntry = bool.fromEnvironment(
  'TUTU_SHOW_SETTINGS',
  defaultValue: true,
);

/// 本地保存的键：登录邮箱、Crisp 会话令牌（每次登录重新生成，不要和别的站点共用）。
const tutuEmailPrefKey = 'tutu_email';
const tutuCrispTokenPrefKey = 'tutu_crisp_token';
