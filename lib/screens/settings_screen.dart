import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/ruijie_api.dart';
import '../l10n/app_strings.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _signInPortal(AppState app, AppStrings s) async {
    try {
      final ok = await app.signInPortal();
      if (!mounted) return;
      if (!ok) {
        showAppSnack(context, s.portalLoginCancelled);
        return;
      }
      showAppSnack(context, s.portalSignInSuccess, success: true);
    } on PortalCancelledException {
      if (mounted) showAppSnack(context, s.portalLoginCancelled);
    } catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          '${s.portalSignInFailed} ${s.describeError(e)}',
          error: true,
        );
      }
    }
  }

  Future<void> _signOutPortal(AppState app, AppStrings s) async {
    final confirmed = await showConfirmDialog(
      context,
      title: s.portalSignOutConfirmTitle,
      body: s.portalSignOutConfirmBody,
      confirmLabel: s.portalSignOut,
      cancelLabel: s.cancel,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await app.signOutPortal();
    if (!mounted) return;
    showAppSnack(context, s.portalSignedOut, success: true);
  }

  Future<void> _editThreshold(AppState app, AppStrings s) async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _ThresholdDialog(current: app.thresholdMb, s: s),
    );
    if (value == null || !mounted) return;
    await app.setThresholdMb(value);
    if (!mounted) return;
    showAppSnack(context, s.thresholdSaved, success: true);
  }

  Future<void> _disconnect(AppState app, AppStrings s) async {
    final confirmed = await showConfirmDialog(
      context,
      title: s.disconnectConfirmTitle,
      body: s.disconnectConfirmBody,
      confirmLabel: s.disconnect,
      cancelLabel: s.cancel,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await app.disconnect();
  }

  Widget _valueRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.slateSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: AppColors.muted),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? '—' : value,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _langOption(
    AppState app, {
    required String code,
    required String label,
    required String badge,
  }) {
    final selected = app.lang == code;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => app.setLang(code),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(
              color: selected ? AppColors.sky : AppColors.slateSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.royal : AppColors.border,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.royal : AppColors.surface,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : AppColors.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.navy : AppColors.muted,
                    ),
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppColors.royal,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = AppStrings(app.lang);
    final site = app.selectedGroup;
    final portalOn = app.hasPortalSession;
    final accountLabel = app.accountName;
    final modeLabel = app.authMode == RuijieApi.modeToken
        ? s.modeToken
        : app.authMode == RuijieApi.modeEmail
        ? s.modeEmail
        : s.modeAppId;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
      children: [
        Text(
          s.settingsTitle,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          s.settingsSubtitle,
          style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
        const SizedBox(height: 18),

        SectionLabel(s.accountSection),
        Panel(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const AppLogo(size: 42, radius: 13),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          accountLabel.isEmpty ? s.appName : accountLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          app.serverUrl.replaceFirst(RegExp(r'^https?://'), ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Pill(
                    label: modeLabel,
                    foreground: AppColors.royal,
                    background: AppColors.sky,
                    icon: app.authMode == RuijieApi.modeToken
                        ? Icons.token_outlined
                        : app.authMode == RuijieApi.modeEmail
                        ? Icons.alternate_email_rounded
                        : Icons.vpn_key_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: AppColors.border),
              _valueRow(
                icon: Icons.dns_outlined,
                label: s.serverLabel,
                value: app.serverUrl,
              ),
              const Divider(height: 1, color: AppColors.border),
              _valueRow(
                icon: Icons.location_on_outlined,
                label: s.siteLabel,
                value: site == null ? '' : '${site.name}  ·  #${site.id}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        SectionLabel(s.portalSection),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: portalOn
                          ? AppColors.greenSoft
                          : AppColors.amberSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      portalOn
                          ? Icons.verified_user_rounded
                          : Icons.shield_outlined,
                      color: portalOn ? AppColors.green : AppColors.amber,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.portalSection,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          portalOn ? s.portalConnected : s.portalDisconnected,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: portalOn ? AppColors.green : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: portalOn ? AppColors.green : AppColors.faint,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Text(
                app.canAutoPortalSignIn
                    ? s.portalAutoNote
                    : s.portalSectionNote,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.muted,
                  height: 1.5,
                ),
              ),
              if (!portalOn && app.canAutoPortalSignIn)
                TextButton.icon(
                  onPressed: app.portalBusy
                      ? null
                      : () => _signInPortal(app, s),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.royal,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: app.portalBusy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(app.portalBusy ? s.connecting : s.portalSignIn),
                ),
              if (app.portalError != null && app.portalError!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    s.describeErrorText(app.portalError!),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.red,
                      height: 1.4,
                    ),
                  ),
                ),
              const SizedBox(height: 13),
              if (portalOn)
                OutlinedButton.icon(
                  onPressed: app.portalBusy
                      ? null
                      : () => _signOutPortal(app, s),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.red,
                    minimumSize: const Size.fromHeight(46),
                    side: BorderSide(
                      color: AppColors.red.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: Text(s.portalSignOut),
                )
              else
                FilledButton.icon(
                  onPressed: app.portalBusy
                      ? null
                      : () => _signInPortal(app, s),
                  style: primaryButtonStyle(height: 48),
                  icon: app.portalBusy
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.lock_open_rounded, size: 18),
                  label: Text(app.portalBusy ? s.connecting : s.portalSignIn),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        SectionLabel(s.languageSection),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.languageLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _langOption(
                    app,
                    code: 'en',
                    label: s.languageEnglish,
                    badge: 'EN',
                  ),
                  const SizedBox(width: 10),
                  _langOption(
                    app,
                    code: 'my',
                    label: s.languageMyanmar,
                    badge: 'MY',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        SectionLabel(s.preferencesSection),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _editThreshold(app, s),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.amberSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.tune_rounded,
                          color: AppColors.amber,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.thresholdLabel,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.thresholdValue(app.thresholdMb),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: AppColors.faint,
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.sky,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.autorenew_rounded,
                        color: AppColors.royal,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        s.autoRefreshOn,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    Switch(
                      value: app.autoRefresh,
                      onChanged: app.setAutoRefresh,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        SectionLabel(s.aboutSection),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const AppLogo(size: 40, radius: 12),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'KG Master',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Voucher Manager',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${s.versionLabel} 1.0.0',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                s.aboutBody,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.muted,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        OutlinedButton.icon(
          onPressed: app.connecting ? null : () => _disconnect(app, s),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.red,
            backgroundColor: AppColors.redSoft.withValues(alpha: 0.45),
            minimumSize: const Size.fromHeight(50),
            side: BorderSide(color: AppColors.red.withValues(alpha: 0.25)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          icon: const Icon(Icons.link_off_rounded, size: 19),
          label: Text(s.disconnect),
        ),
      ],
    );
  }
}

class _ThresholdDialog extends StatefulWidget {
  final int current;
  final AppStrings s;

  const _ThresholdDialog({required this.current, required this.s});

  @override
  State<_ThresholdDialog> createState() => _ThresholdDialogState();
}

class _ThresholdDialogState extends State<_ThresholdDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.current}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = int.tryParse(_controller.text.trim());
    if (value == null || value < 1 || value > 102400) {
      setState(() => _error = widget.s.thresholdInvalid);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      backgroundColor: AppColors.surface,
      title: Text(
        s.thresholdDialogTitle,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      content: SizedBox(
        width: 280,
        child: TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onSubmitted: (_) => _save(),
          decoration: appInputDecoration(
            hintText: s.thresholdDialogHint,
            errorText: _error,
          ).copyWith(suffixText: 'MB'),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: AppColors.muted),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.royal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(s.save),
        ),
      ],
    );
  }
}
