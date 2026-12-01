import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fl_clash/tutu/tutu_config.dart';

class TutuLoginException implements Exception {
  TutuLoginException(this.message);
  final String message;
  @override
  String toString() => message;
}

const _badCredentials = '账号或者密码错误';

/// 服务端返回的失败信息里，属于「账号/密码不对」一类的统一成同一句提示；
/// 验证码之类的其它信息原样显示。
String _friendlyLoginMessage(Object? msg) {
  final text = '${msg ?? ''}'.trim();
  if (text.isEmpty) return _badCredentials;
  if (text.contains('验证码') || text.toLowerCase().contains('captcha')) {
    return text;
  }
  const hints = ['错误', '不存在', '密码', '邮箱', '账号', '用户', '失败'];
  if (hints.any(text.contains)) return _badCredentials;
  return text;
}

/// 用户中心页面其实是登录页（会话没建立）时返回 true。
bool _looksLikeLoginPage(Response<String> page, String html) {
  final path = page.realUri.path.toLowerCase();
  if (path.contains('/auth/login') || path.endsWith('/login')) return true;
  final code = page.statusCode ?? 200;
  if (code == 401 || code == 403) return true;
  return html.contains('name="passwd"') ||
      html.contains("name='passwd'") ||
      html.contains('id="passwd"');
}

/// SSPanel 登录 + 提取订阅链接。
///
/// 流程：POST /auth/login 取得会话 cookie，再 GET /user 页面，
/// 从页面里解析出 /link/<token> 或 /sub/<token> 订阅地址。
/// 不同版本 SSPanel 返回略有差异，解析失败时会给出明确错误。
class SspanelApi {
  SspanelApi()
    : _dio = Dio(
        BaseOptions(
          baseUrl: tutuSite,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          followRedirects: true,
          validateStatus: (code) => code != null && code < 500,
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
                '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

  final Dio _dio;
  final Map<String, String> _cookies = {};

  void _collect(Response<dynamic> r) {
    final list = r.headers['set-cookie'];
    if (list == null) return;
    for (final line in list) {
      final pair = line.split(';').first;
      final i = pair.indexOf('=');
      if (i <= 0) continue;
      final k = pair.substring(0, i).trim();
      final v = pair.substring(i + 1).trim();
      if (v.isEmpty || v == 'deleted') {
        _cookies.remove(k);
      } else {
        _cookies[k] = v;
      }
    }
  }

  Options get _cookieOptions => Options(
    headers: {
      if (_cookies.isNotEmpty)
        'Cookie': _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
    },
  );

  /// 登录并返回订阅链接。
  Future<String> loginAndGetSubscription({
    required String email,
    required String password,
    String code = '',
  }) async {
    final Response<dynamic> res;
    try {
      res = await _dio.post<dynamic>(
        tutuLoginPath,
        data: {
          'email': email,
          'passwd': password,
          'code': code,
          'remember_me': 'week',
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
    } on DioException catch (e) {
      throw TutuLoginException('网络错误，请检查网络后重试（${e.type.name}）');
    }
    _collect(res);

    // 有些站点返回 JSON 却标成 text/html，这里手动解析一次。
    Object? body = res.data;
    if (body is String) {
      try {
        body = jsonDecode(body);
      } catch (_) {}
    }
    if (body is Map) {
      final ret = body['ret'];
      if (ret != 1 && ret != true) {
        throw TutuLoginException(_friendlyLoginMessage(body['msg']));
      }
    } else if (res.statusCode == 401 || res.statusCode == 403) {
      throw TutuLoginException(_badCredentials);
    } else if (res.statusCode != 200) {
      throw TutuLoginException('登录失败（HTTP ${res.statusCode}）');
    }

    final Response<String> page;
    try {
      page = await _dio.get<String>(
        tutuUserPath,
        options: _cookieOptions.copyWith(responseType: ResponseType.plain),
      );
    } on DioException catch (e) {
      throw TutuLoginException('登录成功，但获取订阅失败（${e.type.name}）');
    }
    final html = page.data ?? '';
    final url = extractSubscription(html);
    if (url == null) {
      // 会话没建立，被重定向回登录页：说明账号或密码不对。
      if (_looksLikeLoginPage(page, html)) {
        throw TutuLoginException(_badCredentials);
      }
      throw TutuLoginException('登录成功，但没有在用户中心找到订阅链接，请联系客服');
    }
    return url;
  }

  /// 从用户中心 HTML 中解析订阅链接。
  static String? extractSubscription(String html) {
    final text = html
        .replaceAll('&amp;', '&')
        .replaceAll(r'\/', '/')
        .replaceAll('&#x2F;', '/');
    final re = RegExp(
      r'''https?://[^\s"'<>\\]+?/(?:link|sub)/[A-Za-z0-9_\-]+(?:/[A-Za-z0-9_\-]+)?(?:\?[^\s"'<>\\]*)?''',
    );
    final m = re.firstMatch(text);
    if (m == null) return null;
    var url = m.group(0)!;
    if (tutuSubQuery.isNotEmpty && !url.contains('?')) {
      url = '$url?$tutuSubQuery';
    }
    return url;
  }
}
