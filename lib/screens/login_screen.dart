import 'package:flutter/material.dart';

import '../api/ruijie_api.dart';
import '../l10n/app_strings.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _appId = TextEditingController();
  final _secret = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _token = TextEditingController();
  final _server = TextEditingController(text: RuijieApi.defaultBase);
  String _mode = RuijieApi.modeEmail;
  bool _obscureSecret = true;
  bool _obscurePassword = true;
  bool _seeded = false;
  String? _formError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final app = AppScope.of(context, listen: false);
    _mode = app.authMode;
    _appId.text = app.appId;
    _secret.text = app.appSecret;
    _email.text = app.email;
    _password.text = app.password;
    _token.text = app.accessToken;
    _server.text = app.serverUrl.isEmpty
        ? RuijieApi.defaultBase
        : app.serverUrl;
  }

  @override
  void dispose() {
    _appId.dispose();
    _secret.dispose();
    _email.dispose();
    _password.dispose();
    _token.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _submit(AppState app, AppStrings s) async {
    FocusScope.of(context).unfocus();
    final appId = _appId.text.trim();
    final secret = _secret.text.trim();
    final email = _email.text.trim();
    final password = _password.text;
    final token = _token.text.trim();
    if (_mode == RuijieApi.modeEmail && (email.isEmpty || password.isEmpty)) {
      setState(() => _formError = s.fillFields);
      return;
    }
    if (_mode == RuijieApi.modeEmail && !isValidEmail(email)) {
      setState(() => _formError = s.invalidEmail);
      return;
    }
    if (_mode == RuijieApi.modeAppId && (appId.isEmpty || secret.isEmpty)) {
      setState(() => _formError = s.fillFields);
      return;
    }
    if (_mode == RuijieApi.modeToken && token.isEmpty) {
      setState(() => _formError = s.fillFields);
      return;
    }
    setState(() => _formError = null);
    await app.connect(
      mode: _mode,
      appId: appId,
      secret: secret,
      email: email,
      password: password,
      token: token,
      baseUrl: _server.text.trim().isEmpty
          ? RuijieApi.defaultBase
          : _server.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = AppStrings(app.lang);
    final busy = app.connecting;

    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF081024), AppColors.navy, Color(0xFF102A63)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              0,
              6,
              0,
              MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      const AppLogo(size: 46, radius: 14),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.appName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                              ),
                            ),
                            Text(
                              s.appTagline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.62),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => app.setLang(app.lang == 'en' ? 'my' : 'en'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.translate_rounded, size: 16),
                        label: Text(
                          s.languageToggleLabel,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.cyan.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bolt_rounded,
                              color: Color(0xFF67E8F9),
                              size: 14,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'RUIJIE CLOUD OPENAPI',
                              style: TextStyle(
                                color: Color(0xFFA5F3FC),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        s.heroTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          height: 1.22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.heroSubtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.70),
                          fontSize: 13.5,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 30,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ModeToggle(
                        mode: _mode,
                        labelEmail: s.modeEmail,
                        labelAppId: s.modeAppId,
                        labelToken: s.modeToken,
                        enabled: !busy,
                        onChanged: (value) => setState(() {
                          _mode = value;
                          _formError = null;
                        }),
                      ),
                      const SizedBox(height: 16),
                      if (_mode == RuijieApi.modeEmail) ...[
                        TextField(
                          controller: _email,
                          enabled: !busy,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.email],
                          decoration: appInputDecoration(
                            labelText: s.fieldEmail,
                            hintText: s.emailHint,
                            prefixIcon: const Icon(
                              Icons.alternate_email_rounded,
                              color: AppColors.muted,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _password,
                          enabled: !busy,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.password],
                          decoration: appInputDecoration(
                            labelText: s.fieldPassword,
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.muted,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: AppColors.muted,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ] else if (_mode == RuijieApi.modeAppId) ...[
                        TextField(
                          controller: _appId,
                          enabled: !busy,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: appInputDecoration(
                            labelText: s.fieldAppId,
                            hintText: 'e.g. 8f2c1a7e9b3d4f60',
                            prefixIcon: const Icon(
                              Icons.badge_outlined,
                              color: AppColors.muted,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _secret,
                          enabled: !busy,
                          obscureText: _obscureSecret,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: appInputDecoration(
                            labelText: s.fieldAppSecret,
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.muted,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscureSecret = !_obscureSecret,
                              ),
                              icon: Icon(
                                _obscureSecret
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: AppColors.muted,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ] else
                        TextField(
                          controller: _token,
                          enabled: !busy,
                          maxLines: 2,
                          minLines: 1,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: appInputDecoration(
                            labelText: s.fieldAccessToken,
                            hintText: s.tokenHint,
                            prefixIcon: const Icon(
                              Icons.key_rounded,
                              color: AppColors.muted,
                              size: 20,
                            ),
                          ),
                        ),
                      if (_mode == RuijieApi.modeEmail) ...[
                        const SizedBox(height: 9),
                        Text(
                          s.emailModeNote,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.muted,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: _server,
                        enabled: !busy,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        onSubmitted: busy ? null : (_) => _submit(app, s),
                        decoration: appInputDecoration(
                          labelText: s.fieldCloudServer,
                          hintText: s.serverHint,
                          dense: true,
                          prefixIcon: const Icon(
                            Icons.dns_outlined,
                            color: AppColors.muted,
                            size: 20,
                          ),
                        ),
                      ),
                      if (_formError != null) ...[
                        const SizedBox(height: 12),
                        InlineError(message: _formError!, retryLabel: s.retry),
                      ],
                      if (app.connectionFailure != null) ...[
                        const SizedBox(height: 12),
                        InlineError(
                          message: s.describeError(app.connectionFailure),
                          retryLabel: s.retry,
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: busy ? null : () => _submit(app, s),
                        style: primaryButtonStyle(height: 54),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (busy)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            else
                              const Icon(Icons.link_rounded, size: 20),
                            const SizedBox(width: 9),
                            Flexible(
                              child: Text(
                                busy ? s.connecting : s.connect,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            color: AppColors.faint,
                            size: 14,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              s.secureNote,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _FeatureChip(
                        icon: Icons.confirmation_number_outlined,
                        label: s.navVouchers,
                      ),
                      const SizedBox(width: 8),
                      _FeatureChip(
                        icon: Icons.print_outlined,
                        label: s.printExport,
                      ),
                      const SizedBox(width: 8),
                      _FeatureChip(
                        icon: Icons.people_alt_outlined,
                        label: s.navUsers,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  final String mode;
  final String labelEmail;
  final String labelAppId;
  final String labelToken;
  final bool enabled;
  final ValueChanged<String> onChanged;

  const _ModeToggle({
    required this.mode,
    required this.labelEmail,
    required this.labelAppId,
    required this.labelToken,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget tab(String value, String label, IconData icon) {
      final selected = mode == value;
      return Expanded(
        child: SizedBox(
          height: 52,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: enabled ? () => onChanged(value) : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                decoration: BoxDecoration(
                  color: selected ? AppColors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: AppColors.navy.withValues(alpha: 0.10),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: selected ? AppColors.royal : AppColors.muted,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.8,
                        height: 1.15,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: selected ? AppColors.navy : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.slateSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          tab(RuijieApi.modeEmail, labelEmail, Icons.alternate_email_rounded),
          const SizedBox(width: 4),
          tab(RuijieApi.modeAppId, labelAppId, Icons.vpn_key_outlined),
          const SizedBox(width: 4),
          tab(RuijieApi.modeToken, labelToken, Icons.token_outlined),
        ],
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: const Color(0xFF93C5FD)),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
