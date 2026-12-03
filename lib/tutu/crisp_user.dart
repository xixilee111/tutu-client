import 'dart:convert';
import 'dart:math';

/// 生成不可猜测的 Crisp 会话令牌（CRISP_TOKEN_ID），用来让同一台设备上的对话历史保持连续。
String newCrispToken() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// 把任意字符串变成安全的 JavaScript 字符串字面量（含引号），并避免 </script> 截断页面。
String _js(String v) => jsonEncode(
  v,
).replaceAll('<', r'\u003c').replaceAll('>', r'\u003e').replaceAll('&', r'\u0026');

String _two(int n) => n.toString().padLeft(2, '0');

/// 套餐到期时间的显示格式：2026-12-31 23:59:59（设备本地时区）。
String formatVipTime(DateTime t) =>
    '${t.year}-${_two(t.month)}-${_two(t.day)} '
    '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';

const _template = r'''<!doctype html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<style>html,body{margin:0;height:100%;background:transparent}</style>
<!-- crisp -->
<script type="text/javascript">
window.$crisp=[];
window.CRISP_WEBSITE_ID=__SITE_ID__;
__TOKEN_LINE__
(function(){d=document;s=d.createElement("script");s.src="https://client.crisp.chat/l.js";s.async=1;d.getElementsByTagName("head")[0].appendChild(s);})();
</script>
<!-- crisp push -->
<script>
$crisp.push(["do","chat:show"]);
__USER_PUSH__
// 页面一加载就展开聊天窗口；用户点关闭后又重新展开，避免出现一片空白页。
$crisp.push(["do","chat:open"]);
$crisp.push(["on","chat:closed",function(){$crisp.push(["do","chat:open"]);}]);
</script>
</head>
<body></body>
</html>''';

/// 生成客服页面：官方安装代码 + 用户邮箱 / 套餐到期时间。
/// 值为空的字段不会传给 Crisp。
String buildCrispHtml({
  required String websiteId,
  String tokenId = '',
  String email = '',
  String nickname = '',
  String vipTime = '',
}) {
  final tokenLine = tokenId.isEmpty
      ? ''
      : 'window.CRISP_TOKEN_ID=${_js(tokenId)};';
  final push = StringBuffer();
  if (email.isNotEmpty) {
    push.writeln(r'$crisp.push(["set","user:email",[' + _js(email) + r']]);');
  }
  if (nickname.isNotEmpty) {
    push.writeln(
      r'$crisp.push(["set","user:nickname",[' + _js(nickname) + r']]);',
    );
  }
  if (vipTime.isNotEmpty) {
    push.writeln(
      r'$crisp.push(["set","session:data",[[["VIP_Time",' +
          _js(vipTime) +
          r']]]]);',
    );
  }
  return _template
      .replaceAll('__SITE_ID__', _js(websiteId))
      .replaceAll('__TOKEN_LINE__', tokenLine)
      .replaceAll('__USER_PUSH__', push.toString());
}
