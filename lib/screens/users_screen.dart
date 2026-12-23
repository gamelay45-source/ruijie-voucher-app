import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  Future<void> _copyMac(String mac, AppStrings s) async {
    await Clipboard.setData(ClipboardData(text: formatMacDisplay(mac)));
    if (!mounted) return;
    showAppSnack(context, s.copied, success: true);
  }

  Future<bool> _signInPortal(AppState app, AppStrings s) async {
    try {
      final ok = await app.signInPortal();
      if (!mounted) return false;
      if (!ok) {
        showAppSnack(context, s.portalLoginCancelled);
        return false;
      }
      showAppSnack(context, s.portalSignInSuccess, success: true);
      return true;
    } on PortalCancelledException {
      if (mounted) showAppSnack(context, s.portalLoginCancelled);
      return false;
    } catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          '${s.portalSignInFailed} ${s.describeError(e)}',
          error: true,
        );
      }
      return false;
    }
  }

  Future<bool> _promptPortalSignIn(
    AppState app,
    AppStrings s, {
    required String title,
    required String body,
  }) async {
    final go = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return AppSheet(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.amberSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.shield_outlined,
                        color: AppColors.amber,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                  style: primaryButtonStyle(height: 52),
                  icon: const Icon(Icons.lock_open_rounded, size: 19),
                  label: Text(s.signInRuijie),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(false),
                  style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                  child: Text(s.cancel),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (go != true || !mounted) return false;
    return _signInPortal(app, s);
  }

  Future<void> _handleBlockAction(
    AppState app,
    AppStrings s,
    String mac,
  ) async {
    final norm = normalizeMac(mac);
    if (norm.isEmpty || app.isBlocking(norm)) return;
    final blocked = app.isBlocked(norm);
    final displayMac = formatMacDisplay(norm);

    final confirmed = await showConfirmDialog(
      context,
      title: blocked ? s.unblockConfirmTitle : s.blockConfirmTitle,
      body: blocked
          ? s.unblockConfirmBody(displayMac)
          : s.blockConfirmBody(displayMac),
      confirmLabel: blocked ? s.unblockButton : s.blockButton,
      cancelLabel: s.cancel,
      destructive: !blocked,
    );
    if (!confirmed || !mounted) return;

    if (!app.hasPortalSession) {
      final signedIn = await _promptPortalSignIn(
        app,
        s,
        title: s.portalRequiredTitle,
        body: s.portalRequiredBody,
      );
      if (!signedIn || !mounted) return;
    }

    var canRetry = true;
    while (true) {
      try {
        if (blocked) {
          await app.unblockDevice(norm);
        } else {
          await app.blockDevice(norm);
        }
        if (!mounted) return;
        showAppSnack(
          context,
          blocked ? s.unblockSuccess(displayMac) : s.blockSuccess(displayMac),
          success: true,
        );
        return;
      } on PortalRequiredException {
        if (!mounted) return;
        if (!canRetry) {
          showAppSnack(context, s.portalRequiredBody, error: true);
          return;
        }
        canRetry = false;
        final ok = await _promptPortalSignIn(
          app,
          s,
          title: s.portalRequiredTitle,
          body: s.portalRequiredBody,
        );
        if (!ok || !mounted) return;
      } on PortalExpiredException {
        if (!mounted) return;
        if (!canRetry) {
          showAppSnack(context, s.portalExpired, error: true);
          return;
        }
        canRetry = false;
        final ok = await _promptPortalSignIn(
          app,
          s,
          title: s.portalExpired,
          body: s.portalRequiredBody,
        );
        if (!ok || !mounted) return;
      } catch (e) {
        if (!mounted) return;
        final base = blocked ? s.unblockFailed : s.blockFailed;
        showAppSnack(context, '$base: ${s.describeError(e)}', error: true);
        return;
      }
    }
  }

  Widget _metric(String value, String label, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(AppState app, AppStrings s) {
    final updated = app.usersUpdatedAt;
    final bypassCount = app.bypassClients.length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, Color(0xFF15316E)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.radar_rounded,
                  color: Color(0xFF67E8F9),
                  size: 22,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.onlineSummary(app.onlineUsers.length),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      updated == null
                          ? s.loading
                          : s.updatedAt(formatClock(updated)),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            size: 12,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              s.thresholdChip(app.thresholdMb),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.10)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _metric(
                  '$bypassCount',
                  s.bypassBadge,
                  Icons.gpp_maybe_rounded,
                  const Color(0xFFFBBF24),
                ),
              ),
              Container(
                width: 1,
                height: 30,
                color: Colors.white.withValues(alpha: 0.12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _metric(
                  '${app.blockedMacs.length}',
                  s.blockedBadge,
                  Icons.block_rounded,
                  const Color(0xFF67E8F9),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: AppColors.muted),
          ),
          const SizedBox(width: 7),
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                color: valueColor ?? AppColors.ink,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _clientCard(AppState app, AppStrings s, OnlineClient c, bool bypass) {
    final isBlocked = app.isBlocked(c.mac);
    final busy = app.isBlocking(c.mac);
    final macDisplay = c.mac.isEmpty ? '—' : formatMacDisplay(c.mac);
    final connectionParts = <String>[];
    if (c.ip.isNotEmpty) connectionParts.add(c.ip);
    if (c.ssid.isNotEmpty) connectionParts.add(c.ssid);
    final device = [c.os, c.model].where((e) => e.trim().isNotEmpty).join(' ');
    if (device.isNotEmpty) connectionParts.add(device);
    if (c.connectType.isNotEmpty) connectionParts.add(c.connectType);
    final onlineSeconds = c.onlineSeconds;

    Widget badge;
    if (isBlocked) {
      badge = Pill(
        label: s.blockedBadge,
        foreground: AppColors.red,
        background: AppColors.redSoft,
        icon: Icons.block_rounded,
      );
    } else if (bypass) {
      badge = Pill(
        label: s.bypassBadge,
        foreground: AppColors.amber,
        background: AppColors.amberSoft,
        icon: Icons.gpp_maybe_rounded,
      );
    } else if (c.hasIdentity) {
      badge = Pill(
        label: s.authenticated,
        foreground: AppColors.green,
        background: AppColors.greenSoft,
        icon: Icons.verified_rounded,
      );
    } else {
      badge = Pill(
        label: s.noLogin,
        foreground: AppColors.muted,
        background: AppColors.slateSoft,
        icon: Icons.person_off_outlined,
      );
    }

    final actionColor = isBlocked ? AppColors.green : AppColors.red;
    final actionLabel = busy
        ? (isBlocked ? s.unblockingLabel : s.blockingLabel)
        : (isBlocked ? s.unblockButton : s.blockButton);

    return Panel(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      radius: 18,
      borderColor: bypass && !isBlocked
          ? AppColors.amber.withValues(alpha: 0.55)
          : (isBlocked
                ? AppColors.red.withValues(alpha: 0.35)
                : AppColors.border),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: bypass && !isBlocked
                      ? AppColors.amberSoft
                      : (isBlocked ? AppColors.redSoft : AppColors.sky),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  bypass && !isBlocked
                      ? Icons.gpp_maybe_rounded
                      : (isBlocked
                            ? Icons.block_rounded
                            : Icons.devices_rounded),
                  size: 21,
                  color: bypass && !isBlocked
                      ? AppColors.amber
                      : (isBlocked ? AppColors.red : AppColors.royal),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 7,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          macDisplay,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            letterSpacing: 0.4,
                          ),
                        ),
                        badge,
                      ],
                    ),
                    if (connectionParts.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        connectionParts.join('  ·  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
            decoration: BoxDecoration(
              color: bypass && !isBlocked
                  ? AppColors.amberSoft.withValues(alpha: 0.45)
                  : AppColors.slateSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _infoRow(
                  icon: Icons.verified_user_outlined,
                  label: s.identityLabel,
                  value: c.hasIdentity ? c.identity : s.noLogin,
                  valueColor: c.hasIdentity ? AppColors.green : AppColors.red,
                ),
                _infoRow(
                  icon: Icons.swap_vert_rounded,
                  label: s.dataUsage,
                  value:
                      '${formatBytes(c.totalBytes)}  ↓ ${formatBytes(c.flowDown)} · ↑ ${formatBytes(c.flowUp)}',
                ),
                if (onlineSeconds != null && onlineSeconds > 0)
                  _infoRow(
                    icon: Icons.schedule_rounded,
                    label: s.onlineFor,
                    value: formatDurationSeconds(onlineSeconds),
                  ),
                if (c.rssi != null)
                  _infoRow(
                    icon: Icons.network_wifi_rounded,
                    label: s.signalLabel,
                    value: '${c.rssi} dBm',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: c.mac.isEmpty ? null : () => _copyMac(c.mac, s),
                  style: outlinedButtonStyle().copyWith(
                    minimumSize: const WidgetStatePropertyAll(
                      Size.fromHeight(42),
                    ),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    ),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(
                    s.copyMac,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy || c.mac.isEmpty
                      ? null
                      : () => _handleBlockAction(app, s, c.mac),
                  style: FilledButton.styleFrom(
                    backgroundColor: actionColor,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: actionColor.withValues(
                      alpha: 0.55,
                    ),
                    disabledForegroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(42),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: busy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isBlocked
                              ? Icons.lock_open_rounded
                              : Icons.block_rounded,
                          size: 16,
                        ),
                  label: Text(
                    actionLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _blockedCard(AppState app, AppStrings s, String mac) {
    final norm = normalizeMac(mac);
    final busy = app.isBlocking(norm);
    return Panel(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      radius: 16,
      borderColor: AppColors.red.withValues(alpha: 0.24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.redSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.block_rounded,
                  color: AppColors.red,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatMacDisplay(norm),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.blockedBadge,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: busy ? null : () => _handleBlockAction(app, s, norm),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.green.withValues(alpha: 0.55),
              disabledForegroundColor: Colors.white,
              minimumSize: const Size.fromHeight(42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: busy
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.lock_open_rounded, size: 17),
            label: Text(busy ? s.unblockingLabel : s.unblockButton),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = AppStrings(app.lang);
    final threshold = (app.thresholdMb * 1024 * 1024).toDouble();
    final sorted = List<OnlineClient>.from(app.onlineUsers)
      ..sort((a, b) {
        final ab = a.isBypassRisk(threshold);
        final bb = b.isBypassRisk(threshold);
        if (ab != bb) return ab ? -1 : 1;
        return b.totalBytes.compareTo(a.totalBytes);
      });
    final blocked = app.blockedMacs.toList()..sort();
    final hasUsers = sorted.isNotEmpty;

    return RefreshIndicator(
      color: AppColors.royal,
      onRefresh: () => app.refreshUsers(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.usersTitle,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              s.usersSubtitle,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: s.refresh,
                        onPressed: app.usersLoading
                            ? null
                            : () => app.refreshUsers(),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.sky,
                        ),
                        icon: app.usersLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: AppColors.royal,
                                ),
                              )
                            : const Icon(
                                Icons.refresh_rounded,
                                color: AppColors.royal,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _summaryCard(app, s),
                  const SizedBox(height: 11),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.amberSoft.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.amber.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.shield_outlined,
                            size: 16,
                            color: AppColors.amber,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.bypassInfoBody,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF92400E),
                              height: 1.45,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Panel(
                    padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                    radius: 16,
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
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
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            s.autoRefreshOn,
                            style: const TextStyle(
                              fontSize: 12.5,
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
                  if (app.usersError != null) ...[
                    const SizedBox(height: 10),
                    InlineError(
                      message:
                          '${s.loadFailed}: ${s.describeErrorText(app.usersError!)}',
                      retryLabel: s.retry,
                      onRetry: app.usersLoading
                          ? null
                          : () => app.refreshUsers(),
                    ),
                  ],
                  if (app.usersLoading && app.onlineUsers.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: const LinearProgressIndicator(
                        minHeight: 3,
                        color: AppColors.royal,
                        backgroundColor: AppColors.sky,
                      ),
                    ),
                  ],
                  if (app.usersLoading && app.onlineUsers.isEmpty) ...[
                    const SizedBox(height: 12),
                    Panel(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 19,
                              height: 19,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.royal,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Flexible(
                              child: Text(
                                s.loading,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: AppColors.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else if (app.onlineUsers.isEmpty &&
                      app.usersError == null) ...[
                    const SizedBox(height: 12),
                    Panel(
                      child: EmptyState(
                        icon: Icons.wifi_off_rounded,
                        title: s.noUsersTitle,
                        subtitle: s.noUsersHint,
                        actionLabel: s.refresh,
                        onAction: () => app.refreshUsers(),
                      ),
                    ),
                  ],
                  if (hasUsers) ...[
                    const SizedBox(height: 14),
                    SectionLabel(
                      s.usersTitle,
                      padding: const EdgeInsets.only(bottom: 8),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (hasUsers)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, i) {
                  final c = sorted[i];
                  return _clientCard(app, s, c, c.isBypassRisk(threshold));
                }, childCount: sorted.length),
              ),
            ),
          if (blocked.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SectionLabel(
                  s.blockedDevicesTitle(blocked.length),
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _blockedCard(app, s, blocked[i]),
                  childCount: blocked.length,
                ),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 26)),
        ],
      ),
    );
  }
}
