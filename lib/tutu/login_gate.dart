import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tutu/sspanel_api.dart';
import 'package:fl_clash/tutu/tutu_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const _kSubKey = 'tutu_sub_url';

const _brandA = Color(0xFF6C5CFF);
const _brandB = Color(0xFF24BEFF);

/// 未登录时显示登录页，登录成功后导入订阅并进入原有首页。
class LoginGate extends ConsumerStatefulWidget {
  const LoginGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends ConsumerState<LoginGate> {
  bool? _loggedIn;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _loggedIn = (prefs.getString(_kSubKey) ?? '').isNotEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final v = _loggedIn;
    if (v == null) return const SizedBox.expand();
    if (v) return widget.child;
    return _LoginPage(onLoggedIn: () => setState(() => _loggedIn = true));
  }
}

class _LoginPage extends ConsumerStatefulWidget {
  const _LoginPage({required this.onLoggedIn});
  final VoidCallback onLoggedIn;

  @override
  ConsumerState<_LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<_LoginPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _emailFocus = FocusNode();
  final _passFocus = FocusNode();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final e = p.getString(tutuEmailPrefKey);
      if (e != null && mounted) _email.text = e;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _emailFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = '请输入邮箱和密码');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final url = await SspanelApi().loginAndGetSubscription(
        email: email,
        password: pass,
      );
      await ref.read(profilesActionProvider.notifier).addProfilesFromLinks([
        url,
      ]);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(tutuEmailPrefKey, email);
      // 换账号登录时不沿用上一个账号的客服会话
      await prefs.remove(tutuCrispTokenPrefKey);
      await prefs.setString(_kSubKey, url);
      if (!mounted) return;
      // 登录成功后进入「代理」页（配置页已隐藏）。
      ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.proxies);
      widget.onLoggedIn();
    } on TutuLoginException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = '登录失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    bool obscure = false,
    TextInputType? type,
    VoidCallback? onSubmit,
  }) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: const Color(0x1AFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          ListenableBuilder(
            listenable: controller,
            builder: (_, __) => controller.text.isEmpty
                ? Text(
                    hint,
                    style: const TextStyle(
                      color: Color(0x99FFFFFF),
                      fontSize: 16,
                      decoration: TextDecoration.none,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          EditableText(
            controller: controller,
            focusNode: focusNode,
            obscureText: obscure,
            keyboardType: type,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 16,
              decoration: TextDecoration.none,
            ),
            cursorColor: const Color(0xFFFFFFFF),
            backgroundCursorColor: const Color(0x66FFFFFF),
            selectionColor: const Color(0x55FFFFFF),
            onSubmitted: (_) => onSubmit?.call(),
            textInputAction: onSubmit == null
                ? TextInputAction.next
                : TextInputAction.done,
          ),
        ],
      ),
    );
  }

  Widget _link(String text, String url) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xE6FFFFFF),
          fontSize: 14,
          decoration: TextDecoration.underline,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_brandA, _brandB],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '🚀',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 64, decoration: TextDecoration.none),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '兔兔加速',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '登录你的账号以获取节点',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xCCFFFFFF),
                      fontSize: 14,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 32),
                  _field(
                    controller: _email,
                    focusNode: _emailFocus,
                    hint: '邮箱',
                    type: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 14),
                  _field(
                    controller: _pass,
                    focusNode: _passFocus,
                    hint: '密码',
                    obscure: true,
                    onSubmit: _submit,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFFFE0E0),
                        fontSize: 14,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  GestureDetector(
                    onTap: _submit,
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _busy ? '登录中…' : '登录',
                        style: const TextStyle(
                          color: _brandA,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _link('注册账号', tutuRegisterUrl),
                      const SizedBox(width: 16),
                      _link('忘记密码', tutuResetUrl),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
