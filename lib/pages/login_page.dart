import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/accounts.dart';
import '../core/api.dart';
import '../core/l10n.dart';
import '../core/providers.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  late final TextEditingController _server;
  final TextEditingController _token = TextEditingController();
  late final Session _session;
  bool _trust = true;
  bool _obscure = true;
  bool _loading = false;
  String? _switchingId;
  String? _error;
  String _scheme = 'https';
  bool _serverTouched = false;

  static String _stripScheme(String raw) {
    final s = raw.trim();
    final lower = s.toLowerCase();
    if (lower.startsWith('https://')) return s.substring(8);
    if (lower.startsWith('http://')) return s.substring(7);
    return s;
  }

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider);
    _session = s;
    s.addListener(_onSession);
    if (s.server.trim().toLowerCase().startsWith('http://')) {
      _scheme = 'http';
    }
    _server = TextEditingController(text: _stripScheme(s.server));
    _trust = s.trustSelf;
  }

  void _onSession() {
    if (!mounted) return;
    // 本地偏好异步加载完成后，若用户还没动过输入框，回填上次服务器地址与协议。
    if (!_serverTouched &&
        _server.text.trim().isEmpty &&
        _session.server.isNotEmpty) {
      final raw = _session.server.trim();
      _scheme = raw.toLowerCase().startsWith('http://') ? 'http' : 'https';
      _server.text = _stripScheme(raw);
      _trust = _session.trustSelf;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    _server.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = data?.text?.trim() ?? '';
    if (t.isNotEmpty) {
      _token.text = t;
      setState(() {});
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final host = _stripScheme(_server.text);
    try {
      await ref.read(sessionProvider).login(
            serverUrl: '$_scheme://$host',
            tokenValue: _token.text,
            trust: _trust,
            allow: _scheme == 'http',
          );
      if (mounted && context.mounted) context.go('/');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _error = t('login.failed', {'error': e}));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _switchTo(SavedAccount acc) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _switchingId = acc.id;
      _error = null;
    });
    try {
      await ref.read(sessionProvider).switchAccount(acc.id);
      if (mounted && context.mounted) context.go('/');
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _switchingId = null;
        });
      }
      if (!mounted) return;
      if (e.status == 401 || e.status == 403) {
        await _promptRemoveInvalid(acc);
      } else {
        setState(() => _error = e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = t('login.switchFailed', {'error': e}));
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _switchingId = null;
        });
      }
    }
  }

  Future<void> _promptRemoveInvalid(SavedAccount acc) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('login.tokenInvalidTitle')),
        content: Text(
          t('login.tokenInvalidBody', {
            'login': acc.login,
            'server': acc.server,
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('login.removeAccount')),
          ),
        ],
      ),
    );
    if (remove == true) {
      await ref.read(sessionProvider).removeAccount(acc.id);
    }
  }

  Widget _savedAccountRow(BuildContext context, SavedAccount acc, bool current) {
    final c = context.gc;
    final switching = _switchingId == acc.id;
    return InkWell(
      onTap: _loading ? null : () => _switchTo(acc),
      child: Opacity(
        opacity: _loading && !switching ? 0.55 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              NetAvatar(login: acc.login, url: acc.avatarUrl, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      acc.name.isNotEmpty ? acc.name : acc.login,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      switching ? t('login.switching') : '${acc.login} · ${acc.server}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ],
                ),
              ),
              if (switching)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
                  ),
                )
              else if (current)
                Text(
                  t('login.current'),
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.green),
                )
              else
                Icon(Icons.chevron_right, size: 17, color: c.faint),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _dec(BuildContext context, {String? hint, Widget? suffix}) {
    final c = context.gc;
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: c.faint, fontSize: 13),
      filled: true,
      fillColor: c.inset,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      suffixIcon: suffix,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.accent, width: 1.4),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: context.gc.muted,
        ),
      ),
    );
  }

  Widget _switchRow(
    BuildContext context,
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    final c = context.gc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontSize: 11.5, color: c.muted)),
              ],
            ),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final s = _session;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (s.loggedIn)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => context.go('/'),
                        icon: Icon(Icons.arrow_back, size: 18, color: c.muted),
                        label: Text(t('login.back'), style: TextStyle(fontSize: 13, color: c.muted)),
                      ),
                    ),
                  if (s.accounts.isNotEmpty) ...[
                    Text(
                      t('login.savedAccounts'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CardBox(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: withDividers(
                          s.accounts
                              .map((a) => _savedAccountRow(
                                    context,
                                    a,
                                    a.id == s.activeAccountId,
                                  ))
                              .toList(),
                          c.border,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      t('login.orAddAccount'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'gitea',
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: c.text,
                          height: 1,
                        ),
                      ),
                      Text(
                        'x',
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: c.accent,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t('login.tagline'),
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                  const SizedBox(height: 22),
                  CardBox(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _label(context, t('login.serverAddress')),
                        Row(
                          children: [
                            Text(
                              t('login.protocol'),
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                            const SizedBox(width: 8),
                            SegmentedButton<String>(
                              showSelectedIcon: false,
                              style: ButtonStyle(
                                visualDensity: VisualDensity.compact,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                textStyle: WidgetStateProperty.all(
                                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                              segments: const [
                                ButtonSegment(value: 'https', label: Text('HTTPS')),
                                ButtonSegment(value: 'http', label: Text('HTTP')),
                              ],
                              selected: {_scheme},
                              onSelectionChanged: (v) =>
                                  setState(() => _scheme = v.first),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _server,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          enableSuggestions: false,
                          onChanged: (_) => _serverTouched = true,
                          style: const TextStyle(fontSize: 13.5),
                          decoration: _dec(
                            context,
                            hint: 'gitea.example.com',
                          ),
                        ),
                        const SizedBox(height: 14),
                        _label(context, t('login.tokenLabel')),
                        TextField(
                          controller: _token,
                          obscureText: _obscure,
                          autocorrect: false,
                          enableSuggestions: false,
                          style: const TextStyle(fontSize: 13.5),
                          decoration: _dec(
                            context,
                            hint: t('login.tokenHint'),
                            suffix: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: t('login.paste'),
                                  icon: Icon(Icons.content_paste_rounded, size: 18, color: c.muted),
                                  onPressed: _paste,
                                ),
                                IconButton(
                                  tooltip: _obscure ? t('login.show') : t('login.hide'),
                                  icon: Icon(
                                    _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    size: 18,
                                    color: c.muted,
                                  ),
                                  onPressed: () => setState(() => _obscure = !_obscure),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _switchRow(context, t('login.trustSelf'), t('login.trustSelfSub'), _trust,
                            (v) => setState(() => _trust = v)),
                        if (s.autoLoggingIn) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.accent,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t('login.autoLoggingIn'),
                                  style: TextStyle(fontSize: 12, color: c.muted),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_error != null || s.autoLoginError != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.red.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.red.withValues(alpha: 0.4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.error_outline, size: 16, color: c.red),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        _error ?? s.autoLoginError!,
                                        style: TextStyle(fontSize: 12.5, color: c.red, height: 1.45),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_error == null &&
                                    s.autoLoginError != null &&
                                    !s.autoLoggingIn)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: () => s.retryAutoLogin(),
                                      child: Text(t('common.retry')),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _loading ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: c.accent,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: c.accent.withValues(alpha: 0.5),
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(t('login.connectAndLogin')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    t('login.tokenScopeHint'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: c.faint, height: 1.65),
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
