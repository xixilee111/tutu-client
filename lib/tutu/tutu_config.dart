/// 兔兔加速 站点配置。
///
/// 站点地址在构建时通过 --dart-define=TUTU_SITE=https://你的域名 传入，
/// 也可以直接改下面的默认值。
const tutuSite = String.fromEnvironment(
  'TUTU_SITE',
  defaultValue: 'https://gz2.gleeze.com',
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

String get tutuRenewUrl => '$tutuSite$tutuRenewPath';
