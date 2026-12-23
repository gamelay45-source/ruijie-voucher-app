import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../services/pdf_export_service.dart';
import '../services/voucher_pdf.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

class VouchersScreen extends StatefulWidget {
  final VoidCallback onOpenGenerator;

  const VouchersScreen({super.key, required this.onOpenGenerator});

  @override
  State<VouchersScreen> createState() => _VouchersScreenState();
}

class _VouchersScreenState extends State<VouchersScreen> {
  final TextEditingController _search = TextEditingController();
  int _tab = 0; // 0 = generated, 1 = cloud
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _search.removeListener(_onSearchChanged);
    _search.dispose();
    super.dispose();
  }

  void _selectTab(AppState app, int index) {
    if (_tab == index) return;
    setState(() => _tab = index);
    if (index == 1 &&
        !app.cloudFetched &&
        !app.cloudLoading &&
        app.cloudError == null) {
      app.loadCloudVouchers();
    }
  }

  List<Voucher> _visible(AppState app) {
    final source = _tab == 0 ? app.generated : app.cloudVouchers;
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return source;
    return source
        .where((v) {
          return v.code.toLowerCase().contains(q) ||
              v.packageName.toLowerCase().contains(q) ||
              v.comment.toLowerCase().contains(q);
        })
        .toList(growable: false);
  }

  Future<void> _copy(String code, AppStrings s) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    showAppSnack(context, s.copied, success: true);
  }

  Future<void> _openExport(
    AppState app,
    AppStrings s,
    List<Voucher> source,
  ) async {
    final vouchers = List<Voucher>.from(source);
    if (vouchers.isEmpty) {
      showAppSnack(context, s.exportNoVouchers, error: true);
      return;
    }
    final choice = await showModalBottomSheet<_ExportChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: _PrintExportSheet(count: vouchers.length, s: s),
        );
      },
    );
    if (choice == null || !mounted) return;
    await _runExport(app: app, s: s, vouchers: vouchers, choice: choice);
  }

  Future<void> _runExport({
    required AppState app,
    required AppStrings s,
    required List<Voucher> vouchers,
    required _ExportChoice choice,
  }) async {
    setState(() => _exporting = true);
    final names = <String>{};
    for (final v in vouchers) {
      final n = v.packageName.trim();
      if (n.isNotEmpty) names.add(n);
    }
    final String packageName;
    if (names.length == 1) {
      packageName = names.first;
    } else if (names.length > 1) {
      packageName = s.mixedPackages(names.length);
    } else {
      packageName = '';
    }
    final siteName = app.selectedGroup?.name ?? '';
    try {
      if (choice.share) {
        final ok = await PdfExportService.shareVouchers(
          vouchers: vouchers,
          options: choice.options,
          siteName: siteName,
          packageName: packageName,
        );
        if (!ok && mounted) showAppSnack(context, s.shareFailed, error: true);
      } else {
        await PdfExportService.printVouchers(
          vouchers: vouchers,
          options: choice.options,
          siteName: siteName,
          packageName: packageName,
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          choice.share ? s.shareFailed : s.exportFailed,
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _showDetails(AppState app, AppStrings s, Voucher v) async {
    await showModalBottomSheet<void>(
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
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.sky,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.confirmation_number_rounded,
                        color: AppColors.royal,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.voucherDetails,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.navy, Color(0xFF163373)],
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        s.codeLabel.toUpperCase(),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        v.code,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2.2,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _statusPill(v.status, s, withIcon: true),
                    const SizedBox(width: 8),
                    if (v.local)
                      Pill(
                        label: s.tabGenerated,
                        foreground: AppColors.violet,
                        background: AppColors.violetSoft,
                        icon: Icons.smartphone_rounded,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _DetailRow(
                  label: s.packageLabel,
                  value: v.packageName.isEmpty ? '—' : v.packageName,
                ),
                if (v.timePeriodMinutes > 0)
                  _DetailRow(
                    label: s.validityLabel,
                    value: s.validity(v.timePeriodMinutes),
                  ),
                if (v.price > 0)
                  _DetailRow(label: s.price, value: formatNumber(v.price)),
                if (v.usedTimeMinutes != null && v.usedTimeMinutes! > 0)
                  _DetailRow(
                    label: s.usedTimeLabel,
                    value: s.validity(v.usedTimeMinutes!),
                  ),
                if (v.createTimeMs != null)
                  _DetailRow(
                    label: s.createdAt,
                    value: formatDateTimeMs(v.createTimeMs),
                  ),
                if (v.expiryTimeMs != null)
                  _DetailRow(
                    label: s.expiresAt,
                    value: formatDateTimeMs(v.expiryTimeMs),
                  ),
                if (v.comment.trim().isNotEmpty)
                  _DetailRow(label: s.commentLabel, value: v.comment.trim()),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _copy(v.code, s);
                        },
                        style: outlinedButtonStyle().copyWith(
                          minimumSize: const WidgetStatePropertyAll(
                            Size.fromHeight(48),
                          ),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: Text(s.copyCode),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          Future<void>.delayed(
                            const Duration(milliseconds: 180),
                            () {
                              if (mounted) _openExport(app, s, [v]);
                            },
                          );
                        },
                        style: primaryButtonStyle(height: 48),
                        icon: const Icon(Icons.print_rounded, size: 18),
                        label: Text(
                          s.printExport,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statusPill(String status, AppStrings s, {bool withIcon = false}) {
    switch (status) {
      case 'unused':
        return Pill(
          label: s.statusUnused,
          foreground: AppColors.green,
          background: AppColors.greenSoft,
          icon: withIcon ? Icons.check_circle_outline_rounded : null,
        );
      case 'inuse':
        return Pill(
          label: s.statusInUse,
          foreground: AppColors.royal,
          background: AppColors.sky,
          icon: withIcon ? Icons.bolt_rounded : null,
        );
      case 'expired':
        return Pill(
          label: s.statusExpired,
          foreground: AppColors.red,
          background: AppColors.redSoft,
          icon: withIcon ? Icons.block_rounded : null,
        );
      default:
        return Pill(
          label: s.statusUnknown,
          foreground: AppColors.muted,
          background: AppColors.slateSoft,
          icon: withIcon ? Icons.help_outline_rounded : null,
        );
    }
  }

  String _tileMeta(Voucher v, AppStrings s) {
    final parts = <String>[];
    if (v.packageName.trim().isNotEmpty) parts.add(v.packageName.trim());
    if (v.timePeriodMinutes > 0) parts.add(s.validity(v.timePeriodMinutes));
    return parts.join('  ·  ');
  }

  Widget _voucherTile(Voucher v, AppState app, AppStrings s) {
    final meta = _tileMeta(v, s);
    return Panel(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 11, 6, 11),
      radius: 16,
      onTap: () => _showDetails(app, s, v),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.sky,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.confirmation_number_rounded,
              color: AppColors.royal,
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _statusPill(v.status, s),
                    if (meta.isNotEmpty)
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: s.copyCode,
            onPressed: () => _copy(v.code, s),
            style: IconButton.styleFrom(
              foregroundColor: AppColors.muted,
              minimumSize: const Size(36, 36),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.copy_rounded, size: 17),
          ),
        ],
      ),
    );
  }

  Widget _emptyContent(AppState app, AppStrings s, List<Voucher> visible) {
    if (visible.isNotEmpty) return const SizedBox.shrink();
    if (_tab == 0) {
      if (app.generated.isEmpty) {
        return Panel(
          child: EmptyState(
            icon: Icons.confirmation_number_outlined,
            title: s.noVouchersTitle,
            subtitle: s.noGeneratedHint,
            actionLabel: s.generateButton,
            onAction: widget.onOpenGenerator,
          ),
        );
      }
      return Panel(
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: s.noSearchResults,
          subtitle: s.noSearchHint,
        ),
      );
    }

    if (app.cloudLoading && app.cloudVouchers.isEmpty) {
      return Panel(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.3,
                  color: AppColors.royal,
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  s.loadingCloud,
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
      );
    }
    if (app.cloudError != null && app.cloudVouchers.isEmpty) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InlineError(
              message:
                  '${s.loadFailed}: ${s.describeErrorText(app.cloudError!)}',
              retryLabel: s.retry,
              onRetry: app.cloudLoading ? null : () => app.loadCloudVouchers(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: app.cloudLoading
                  ? null
                  : () => app.loadCloudVouchers(),
              style: softButtonStyle(color: AppColors.royal),
              icon: const Icon(
                Icons.cloud_download_outlined,
                size: 18,
                color: Colors.white,
              ),
              label: Text(
                s.loadFromCloud,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }
    if (app.cloudVouchers.isEmpty) {
      return Panel(
        child: EmptyState(
          icon: Icons.cloud_download_outlined,
          title: s.noVouchersTitle,
          subtitle: s.noVouchersHint,
          actionLabel: app.cloudLoading ? s.loadingCloud : s.loadFromCloud,
          onAction: app.cloudLoading ? null : () => app.loadCloudVouchers(),
        ),
      );
    }
    return Panel(
      child: EmptyState(
        icon: Icons.search_off_rounded,
        title: s.noSearchResults,
        subtitle: s.noSearchHint,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = AppStrings(app.lang);
    final visible = _visible(app);
    final query = _search.text.trim();
    final cloudCount = app.cloudFetched ? '${app.cloudVouchers.length}' : null;

    return RefreshIndicator(
      color: AppColors.royal,
      onRefresh: () async {
        if (_tab == 1) await app.loadCloudVouchers();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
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
                              s.vouchersTitle,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              s.vouchersSubtitle,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_tab == 1)
                        IconButton(
                          tooltip: s.refresh,
                          onPressed: app.cloudLoading
                              ? null
                              : () => app.loadCloudVouchers(),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.sky,
                          ),
                          icon: app.cloudLoading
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
                  _tabSwitch(
                    generatedLabel: s.tabGenerated,
                    generatedCount: '${app.generated.length}',
                    cloudLabel: s.tabCloud,
                    cloudCount: cloudCount,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    decoration: appInputDecoration(
                      hintText: s.searchVouchers,
                      dense: true,
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.muted,
                        size: 20,
                      ),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              onPressed: _search.clear,
                              icon: const Icon(
                                Icons.close_rounded,
                                color: AppColors.muted,
                                size: 18,
                              ),
                            ),
                    ),
                  ),
                  if (_tab == 1 &&
                      app.cloudLoading &&
                      app.cloudVouchers.isNotEmpty) ...[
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
                  if (_tab == 1 &&
                      app.cloudError != null &&
                      app.cloudVouchers.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    InlineError(
                      message:
                          '${s.loadFailed}: ${s.describeErrorText(app.cloudError!)}',
                      retryLabel: s.retry,
                      onRetry: app.cloudLoading
                          ? null
                          : () => app.loadCloudVouchers(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (visible.isNotEmpty) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.voucherCount(visible.length),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                        if (query.isNotEmpty)
                          TextButton(
                            onPressed: _search.clear,
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.royal,
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              s.cancel,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _exporting
                          ? null
                          : () => _openExport(app, s, visible),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppColors.navy.withValues(
                          alpha: 0.55,
                        ),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: _exporting
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.print_rounded, size: 19),
                      label: Text(_exporting ? s.exporting : s.printExport),
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    _emptyContent(app, s, visible),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),
          ),
          if (visible.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _voucherTile(visible[i], app, s),
                  childCount: visible.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tabSwitch({
    required String generatedLabel,
    required String generatedCount,
    required String cloudLabel,
    required String? cloudCount,
  }) {
    Widget tab(int index, String label, String? count, IconData icon) {
      final selected = _tab == index;
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _selectTab(AppScope.of(context, listen: false), index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? AppColors.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: AppColors.navy.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: selected ? AppColors.royal : AppColors.muted,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: selected ? AppColors.navy : AppColors.muted,
                      ),
                    ),
                  ),
                  if (count != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.sky : AppColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        count,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: selected ? AppColors.royal : AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ],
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
          tab(0, generatedLabel, generatedCount, Icons.smartphone_rounded),
          const SizedBox(width: 4),
          tab(1, cloudLabel, cloudCount, Icons.cloud_outlined),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportChoice {
  final VoucherPdfOptions options;
  final bool share;

  const _ExportChoice({required this.options, required this.share});
}

class _PrintExportSheet extends StatefulWidget {
  final int count;
  final AppStrings s;

  const _PrintExportSheet({required this.count, required this.s});

  @override
  State<_PrintExportSheet> createState() => _PrintExportSheetState();
}

class _PrintExportSheetState extends State<_PrintExportSheet> {
  late final TextEditingController _header;
  late final TextEditingController _footer;
  bool _showPrice = true;

  @override
  void initState() {
    super.initState();
    _header = TextEditingController(text: widget.s.pdfHeaderDefaultText);
    _footer = TextEditingController(text: widget.s.pdfFooterDefaultText);
  }

  @override
  void dispose() {
    _header.dispose();
    _footer.dispose();
    super.dispose();
  }

  void _submit(bool share) {
    final s = widget.s;
    final header = _header.text.trim();
    final footer = _footer.text.trim();
    Navigator.of(context).pop(
      _ExportChoice(
        share: share,
        options: VoucherPdfOptions(
          header: header.isEmpty ? s.pdfHeaderDefaultText : header,
          footer: footer.isEmpty ? s.pdfFooterDefaultText : footer,
          showPrice: _showPrice,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return AppSheet(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.sky,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.print_rounded,
                    color: AppColors.royal,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.exportTitle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.exportSubtitle(widget.count),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _header,
              textInputAction: TextInputAction.next,
              decoration: appInputDecoration(
                labelText: s.pdfHeaderLabel,
                prefixIcon: const Icon(
                  Icons.title_rounded,
                  color: AppColors.muted,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _footer,
              textInputAction: TextInputAction.done,
              decoration: appInputDecoration(
                labelText: s.pdfFooterLabel,
                prefixIcon: const Icon(
                  Icons.short_text_rounded,
                  color: AppColors.muted,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.showPriceOnPdf,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Switch(
                  value: _showPrice,
                  onChanged: (v) => setState(() => _showPrice = v),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: AppColors.faint,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    s.pdfNote,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _submit(false),
              style: primaryButtonStyle(height: 50),
              icon: const Icon(Icons.print_rounded, size: 19),
              label: Text(s.printAction),
            ),
            const SizedBox(height: 9),
            OutlinedButton.icon(
              onPressed: () => _submit(true),
              style: outlinedButtonStyle().copyWith(
                minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
              ),
              icon: const Icon(Icons.ios_share_rounded, size: 18),
              label: Text(s.shareAction),
            ),
          ],
        ),
      ),
    );
  }
}
