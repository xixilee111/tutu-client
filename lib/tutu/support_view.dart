import 'dart:async';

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

/// 客服页：内嵌 Crisp 在线客服，并把用户邮箱和套餐到期时间传给 Crisp。

class SupportView extends ConsumerStatefulWidget {
  const SupportView({super.key});

  @override
  ConsumerState<SupportView> createState() => _SupportViewState();
}

class _SupportViewState extends ConsumerState<SupportView> {
  wv.WebViewController? _controller;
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
      body: _controller == null
          ? const SizedBox.expand()
          : wv.WebViewWidget(controller: _controller!),
    );
  }
}
