import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

class GeneratorScreen extends StatefulWidget {
  final VoidCallback onOpenVouchers;

  const GeneratorScreen({super.key, required this.onOpenVouchers});

  @override
  State<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends State<GeneratorScreen> {
  final _quantity = TextEditingController(text: '10');
  final _comment = TextEditingController();
  int? _selectedPackageId;
  int? _groupId;
  String _format = 'numeric';
  double _codeSize = 8;
  String? _formError;
  int? _lastBatchCount;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    if (_groupId != app.selectedGroupId) {
      _groupId = app.selectedGroupId;
      _selectedPackageId = null;
      _formError = null;
      _lastBatchCount = null;
    }
  }

  @override
  void dispose() {
    _quantity.dispose();
    _comment.dispose();
    super.dispose();
  }

  VoucherPackage? _selectedPackage(AppState app) {
    if (app.packages.isEmpty) return null;
    for (final p in app.packages) {
      if (p.id == _selectedPackageId) return p;
    }
    return null;
  }

  Future<void> _openPackagePicker(AppState app, AppStrings s) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return AppSheet(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.58,
            child: Column(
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
                        Icons.inventory_2_outlined,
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
                            s.packageLabel,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            '${app.packages.length}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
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
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 8),
                    itemCount: app.packages.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final p = app.packages[i];
                      final selected = p.id == _selectedPackageId;
                      final meta = _metaParts(p, s).join('  ·  ');
                      return Material(
                        color: selected
                            ? AppColors.sky.withValues(alpha: 0.65)
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            if (!mounted) return;
                            setState(() {
                              _selectedPackageId = p.id;
                              _formError = null;
                              _lastBatchCount = null;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: selected
                                    ? AppColors.royal
                                    : AppColors.border,
                                width: selected ? 1.4 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.royal
                                        : AppColors.slateSoft,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(
                                    Icons.wifi_tethering_rounded,
                                    size: 19,
                                    color: selected
                                        ? Colors.white
                                        : AppColors.muted,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name.isEmpty
                                            ? '${s.packageLabel} #${p.id}'
                                            : p.name,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      if (meta.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          meta,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Icon(
                                  selected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  color: selected
                                      ? AppColors.royal
                                      : AppColors.faint,
                                  size: 21,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<String> _metaParts(VoucherPackage p, AppStrings s) {
    final parts = <String>[];
    if (p.timePeriodMinutes > 0) parts.add(s.validity(p.timePeriodMinutes));
    if (p.quota > 0) parts.add('${formatNumber(p.quota)} ${s.quotaLabel}');
    if (p.noOfDevice > 0) parts.add('${p.noOfDevice} ${s.devices}');
    if (p.speedLabel.isNotEmpty) parts.add(p.speedLabel);
    if (p.price > 0) parts.add('${s.price} ${formatNumber(p.price)}');
    return parts;
  }

  Future<void> _generate(AppState app, AppStrings s) async {
    FocusScope.of(context).unfocus();
    final pkg = _selectedPackage(app);
    if (pkg == null) {
      setState(() {
        _formError = s.packageRequired;
        _lastBatchCount = null;
      });
      return;
    }
    if (pkg.authProfileId.isEmpty) {
      setState(() {
        _formError = s.packageNotReady;
        _lastBatchCount = null;
      });
      return;
    }
    final qty = int.tryParse(_quantity.text.trim());
    if (qty == null || qty < 1 || qty > 2000) {
      setState(() {
        _formError = s.invalidQuantity;
        _lastBatchCount = null;
      });
      return;
    }
    setState(() {
      _formError = null;
      _lastBatchCount = null;
    });
    try {
      final count = await app.generateVouchers(
        package: pkg,
        quantity: qty,
        codeFormat: _format,
        codeSize: _codeSize.round(),
        comment: _comment.text.trim(),
      );
      if (!mounted) return;
      setState(() => _lastBatchCount = count);
      showAppSnack(context, s.generatedSuccess(count), success: true);
    } catch (e) {
      if (!mounted) return;
      final partial = app.lastGeneratedCount;
      setState(() {
        _lastBatchCount = partial > 0 ? partial : null;
        _formError = partial > 0
            ? '${s.partialGenerated(partial)} ${s.describeError(e)}'
            : s.describeError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = AppStrings(app.lang);
    final busy = app.generating;
    final pkg = _selectedPackage(app);

    return RefreshIndicator(
      color: AppColors.royal,
      onRefresh: () => app.loadPackages(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.generateTitle,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      s.generateSubtitle,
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
                onPressed: busy || app.packagesLoading
                    ? null
                    : () => app.loadPackages(force: true),
                icon: const Icon(Icons.refresh_rounded, color: AppColors.royal),
                style: IconButton.styleFrom(backgroundColor: AppColors.sky),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (app.packagesLoading && app.packages.isEmpty)
            Panel(
              child: Row(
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
                  Text(
                    s.packagesLoading,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          else if (app.packagesError != null && app.packages.isEmpty)
            Panel(
              padding: const EdgeInsets.all(14),
              child: InlineError(
                message:
                    '${s.loadFailed}: ${s.describeErrorText(app.packagesError!)}',
                retryLabel: s.retry,
                onRetry: () => app.loadPackages(force: true),
              ),
            )
          else if (app.packages.isEmpty)
            Panel(
              child: EmptyState(
                icon: Icons.inventory_2_outlined,
                title: s.noPackagesTitle,
                subtitle: s.noPackagesHint,
                actionLabel: s.refresh,
                onAction: () => app.loadPackages(force: true),
              ),
            )
          else ...[
            SectionLabel(s.packageLabel),
            Panel(
              padding: const EdgeInsets.all(14),
              onTap: busy ? null : () => _openPackagePicker(app, s),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.royal, AppColors.blue],
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.inventory_2_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pkg == null
                              ? s.packageHint
                              : (pkg.name.isEmpty
                                    ? '${s.packageLabel} #${pkg.id}'
                                    : pkg.name),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: pkg == null
                                ? AppColors.muted
                                : AppColors.ink,
                          ),
                        ),
                        if (pkg != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            _metaParts(pkg, s).join('  ·  '),
                            maxLines: 2,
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
                  const SizedBox(width: 8),
                  Icon(
                    busy
                        ? Icons.hourglass_top_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.muted,
                  ),
                ],
              ),
            ),
            if (pkg != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  Pill(
                    label:
                        '${s.validityLabel}: ${s.validity(pkg.timePeriodMinutes)}',
                    foreground: AppColors.royal,
                    background: AppColors.sky,
                    icon: Icons.schedule_rounded,
                  ),
                  if (pkg.noOfDevice > 0)
                    Pill(
                      label: '${s.devices}: ${pkg.noOfDevice}',
                      foreground: AppColors.violet,
                      background: AppColors.violetSoft,
                      icon: Icons.devices_rounded,
                    ),
                  if (pkg.price > 0)
                    Pill(
                      label: '${s.price}: ${formatNumber(pkg.price)}',
                      foreground: AppColors.green,
                      background: AppColors.greenSoft,
                      icon: Icons.sell_outlined,
                    ),
                  if (pkg.speedLabel.isNotEmpty)
                    Pill(
                      label: pkg.speedLabel,
                      foreground: AppColors.amber,
                      background: AppColors.amberSoft,
                      icon: Icons.speed_rounded,
                    ),
                ],
              ),
            ],
            if (app.packagesError != null) ...[
              const SizedBox(height: 10),
              InlineError(
                message:
                    '${s.loadFailed}: ${s.describeErrorText(app.packagesError!)}',
                retryLabel: s.retry,
                onRetry: () => app.loadPackages(force: true),
              ),
            ],
            const SizedBox(height: 18),
            Panel(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _quantity,
                          enabled: !busy,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: appInputDecoration(
                            labelText: s.quantityLabel,
                            hintText: s.quantityHint,
                            prefixIcon: const Icon(
                              Icons.tag_rounded,
                              color: AppColors.muted,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.codeFormatLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _formatChip(
                        'numeric',
                        s.formatNumeric,
                        Icons.pin_rounded,
                        busy,
                      ),
                      _formatChip(
                        'alnum',
                        s.formatAlnum,
                        Icons.shuffle_rounded,
                        busy,
                      ),
                      _formatChip(
                        'alpha',
                        s.formatAlpha,
                        Icons.abc_rounded,
                        busy,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.codeLengthLabel,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      Pill(
                        label: s.chars(_codeSize.round()),
                        foreground: AppColors.royal,
                        background: AppColors.sky,
                      ),
                    ],
                  ),
                  Slider(
                    value: _codeSize,
                    min: 6,
                    max: 9,
                    divisions: 3,
                    label: '${_codeSize.round()}',
                    activeColor: AppColors.royal,
                    inactiveColor: AppColors.sky,
                    onChanged: busy
                        ? null
                        : (v) => setState(() => _codeSize = v),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _comment,
                    enabled: !busy,
                    maxLength: 60,
                    decoration: appInputDecoration(
                      labelText: s.commentLabel,
                      hintText: s.commentHint,
                      prefixIcon: const Icon(
                        Icons.notes_rounded,
                        color: AppColors.muted,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_formError != null) ...[
            const SizedBox(height: 12),
            InlineError(message: _formError!, retryLabel: s.close),
          ],
          if (_lastBatchCount != null && _lastBatchCount! > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.greenSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.green.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.green,
                        size: 21,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.generatedSuccess(_lastBatchCount!),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: widget.onOpenVouchers,
                    style: softButtonStyle(color: AppColors.green),
                    icon: const Icon(
                      Icons.confirmation_number_outlined,
                      size: 18,
                      color: Colors.white,
                    ),
                    label: Text(
                      s.viewGenerated,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (app.packages.isNotEmpty) ...[
            const SizedBox(height: 16),
            if (busy) ...[
              Panel(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: AppColors.royal,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.progressGenerated(
                              app.generatedDone,
                              app.generatedTotal,
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: app.generatedTotal > 0
                            ? (app.generatedDone / app.generatedTotal).clamp(
                                0.0,
                                1.0,
                              )
                            : null,
                        minHeight: 7,
                        color: AppColors.royal,
                        backgroundColor: AppColors.sky,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: busy ? null : () => _generate(app, s),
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
                    const Icon(Icons.auto_awesome_rounded, size: 19),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      busy ? s.generatingButton : s.generateButton,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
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
                    s.maxPerCallNote,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _formatChip(String value, String label, IconData icon, bool disabled) {
    final selected = _format == value;
    return ChoiceChip(
      selected: selected,
      onSelected: disabled ? null : (_) => setState(() => _format = value),
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? AppColors.royal : AppColors.muted,
      ),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        color: selected ? AppColors.navy : AppColors.muted,
      ),
      selectedColor: AppColors.sky,
      backgroundColor: AppColors.slateSoft,
      side: BorderSide(
        color: selected
            ? AppColors.royal.withValues(alpha: 0.4)
            : AppColors.border,
      ),
      showCheckmark: false,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
