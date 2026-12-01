import 'package:dio/dio.dart';
import 'package:fl_clash/tutu/tutu_config.dart';

class TutuLoginException implements Exception {
  TutuLoginException(this.message);
  final String message;
  @override
  String toString() => message;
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

    final body = res.data;
    if (body is Map) {
      final ret = body['ret'];
      if (ret != 1 && ret != true) {
        throw TutuLoginException('${body['msg'] ?? '登录失败，请检查账号或密码'}');
      }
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
