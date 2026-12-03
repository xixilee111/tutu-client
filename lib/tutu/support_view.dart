import 'dart:async';
import 'dart:io' as io;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tutu/crisp_user.dart';
import 'package:fl_clash/tutu/tutu_config.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/tools.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart' as wv;
import 'package:webview_flutter_windows/webview_flutter_windows.dart' as wvw;

/// 客服页：内嵌 Crisp 在线客服，并把用户邮箱和套餐到期时间传给 Crisp。
/// 安卓用 webview_flutter，Windows 用 webview_flutter_windows（基于 WebView2）。
class SupportView extends ConsumerStatefulWidget {
  const SupportView({super.key});

  @override
  ConsumerState<SupportView> createState() => _SupportViewState();
}

class _SupportViewState extends ConsumerState<SupportView> {
  wv.WebViewController? _controller; // 安卓
  String? _windowsHtml; // Windows
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(tutuEmailPrefKey) ?? '';
    var token = prefs.getString(tutuCrispTokenPrefKey) ?? '';
    if (token.isEmpty) {
      token = newCrispToken();
      await prefs.setString(tutuCrispTokenPrefKey, token);
    }
    // 套餐到期时间取自订阅信息（订阅更新时自动刷新）。
    final expire = ref.read(currentProfileProvider)?.subscriptionInfo?.expire ?? 0;
    final vipTime = expire > 0
        ? formatVipTime(DateTime.fromMillisecondsSinceEpoch(expire * 1000))
        : '';
    final html = buildCrispHtml(
      websiteId: tutuCrispWebsiteId,
      tokenId: token,
      email: email,
      vipTime: vipTime,
    );
    if (io.Platform.isWindows) {
      if (!mounted) return;
      setState(() {
        _windowsHtml = html;
        _loading = false;
      });
      return;
    }
    final controller = wv.WebViewController()
      ..setJavaScriptMode(wv.JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        wv.NavigationDelegate(
          onNavigationRequest: _onNavigation,
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      )
      ..loadHtmlString(html, baseUrl: tutuSite);
    if (!mounted) return;
    setState(() => _controller = controller);
  }

  /// 聊天里点到的外部链接交给系统浏览器，页面本身只允许本站和 Crisp 的域名。
  wv.NavigationDecision _onNavigation(wv.NavigationRequest request) {
    if (!request.isMainFrame) return wv.NavigationDecision.navigate;
    final url = request.url;
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? '';
    final siteHost = Uri.tryParse(tutuSite)?.host ?? '';
    final internal =
        url.startsWith('about:') ||
        url.startsWith('data:') ||
        host.isEmpty ||
        host == siteHost ||
        host.endsWith('crisp.chat');
    if (internal) return wv.NavigationDecision.navigate;
    if (uri != null) {
      unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
    }
    return wv.NavigationDecision.prevent;
  }

  Widget _body() {
    if (io.Platform.isWindows) {
      final html = _windowsHtml;
      return html == null
          ? const SizedBox.expand()
          : _WindowsCrispPane(html: html);
    }
    final controller = _controller;
    return controller == null
        ? const SizedBox.expand()
        : wv.WebViewWidget(controller: controller);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      title: '客服',
      isLoading: _loading,
      resizeToAvoidBottomInset: true,
      actions: [
        if (tutuShowSettingsEntry)
          AppBarActionButton(
            data: IconButtonData(
              glyph: AppGlyphs.settings,
              tooltip: '设置',
              onPressed: () =>
                  unawaited(BaseNavigator.push(context, const ToolsView())),
            ),
          ),
      ],
      body: _body(),
    );
  }
}

/// Windows 版客服内容：用 WebView2 加载一个本地页面（映射成 https://tutu.support/ 以获得正常的网页来源）。
class _WindowsCrispPane extends StatefulWidget {
  const _WindowsCrispPane({required this.html});

  final String html;

  @override
  State<_WindowsCrispPane> createState() => _WindowsCrispPaneState();
}

class _WindowsCrispPaneState extends State<_WindowsCrispPane> {
  static const _host = 'tutu.support';

  final _controller = wvw.WebviewController();
  StreamSubscription<String>? _urlSub;
  io.Directory? _dir;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    try {
      await _controller.initialize();
      // 聊天里点开的链接会在当前页打开，下面监听到后改交给系统浏览器并退回聊天页。
      await _controller.setPopupWindowPolicy(
        wvw.WebviewPopupWindowPolicy.sameWindow,
      );
      await _controller.setBackgroundColor(const Color(0x00000000));
      final dir = await io.Directory.systemTemp.createTemp('tutu_support_');
      _dir = dir;
      await io.File(
        '${dir.path}${io.Platform.pathSeparator}index.html',
      ).writeAsString(widget.html);
      await _controller.addVirtualHostNameMapping(
        _host,
        dir.path,
        wvw.WebviewHostResourceAccessKind.allow,
      );
      _urlSub = _controller.url.listen(_onUrl);
      await _controller.loadUrl('https://$_host/index.html');
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (uri.scheme != 'http' && uri.scheme != 'https') return;
    if (uri.host.isEmpty || uri.host == _host) return;
    unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
    unawaited(_controller.goBack());
  }

  @override
  void dispose() {
    unawaited(_urlSub?.cancel());
    unawaited(_controller.dispose());
    final dir = _dir;
    if (dir != null) {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '客服页需要 Microsoft Edge WebView2 运行时，请先安装后再打开。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: context.colorScheme.onSurface,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => launchUrl(
                  Uri.parse('https://developer.microsoft.com/microsoft-edge/webview2/'),
                  mode: LaunchMode.externalApplication,
                ),
                child: Text(
                  '前往下载',
                  style: TextStyle(
                    fontSize: 15,
                    color: context.colorScheme.primary,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (!_ready) return const SizedBox.expand();
    return wvw.Webview(_controller);
  }
}
