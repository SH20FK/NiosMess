import 'package:flutter/foundation.dart' show LicenseEntry, LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:flutter_m3shapes/flutter_m3shapes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/constants/build_info.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/widgets/empty_state_widget.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

class _PackageLicenses {
  const _PackageLicenses({required this.name, required this.entries});

  final String name;
  final List<LicenseEntry> entries;
}

/// Material 3 Expressive open-source licenses browser built on [SettingsShell].
class SettingsLicensesScreen extends ConsumerStatefulWidget {
  const SettingsLicensesScreen({super.key});

  @override
  ConsumerState<SettingsLicensesScreen> createState() =>
      _SettingsLicensesScreenState();
}

class _SettingsLicensesScreenState
    extends ConsumerState<SettingsLicensesScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<_PackageLicenses> _packages = const <_PackageLicenses>[];
  String _query = '';
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadLicenses();
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final String next = _searchController.text.trim().toLowerCase();
    if (next != _query) {
      setState(() => _query = next);
    }
  }

  Future<void> _loadLicenses() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final Map<String, List<LicenseEntry>> grouped =
          <String, List<LicenseEntry>>{};
      await for (final LicenseEntry entry in LicenseRegistry.licenses) {
        for (final String pkg in entry.packages) {
          grouped.putIfAbsent(pkg, () => <LicenseEntry>[]).add(entry);
        }
      }
      final List<String> sortedKeys = grouped.keys.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      final List<_PackageLicenses> result = <_PackageLicenses>[
        for (final String pkg in sortedKeys)
          _PackageLicenses(
            name: pkg,
            entries: List<LicenseEntry>.unmodifiable(grouped[pkg]!),
          ),
      ];
      if (!mounted) return;
      setState(() {
        _packages = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  List<_PackageLicenses> get _filteredPackages {
    if (_query.isEmpty) return _packages;
    return _packages
        .where((pkg) => pkg.name.toLowerCase().contains(_query))
        .toList(growable: false);
  }

  void _openPackage(_PackageLicenses pkg) {
    HapticService.tap();
    AppModal.showSheet<void>(
      context: context,
      maxWidth: 680,
      isScrollable: true,
      title: pkg.name,
      builder: (BuildContext sheetContext) {
        final ColorScheme scheme = Theme.of(sheetContext).colorScheme;
        final TextTheme textTheme = Theme.of(sheetContext).textTheme;
        final double outer = SettingsSection.outerRadius(sheetContext);
        final double inner = SettingsSection.innerRadius(sheetContext);
        final String fullText = pkg.entries
            .map(
              (LicenseEntry e) =>
                  e.paragraphs.map((p) => p.text.trim()).join('\n\n'),
            )
            .join('\n\n---\n\n');

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < pkg.entries.length; i++) ...[
                      if (i != 0) const SizedBox(height: 2),
                      Material(
                        color: scheme.surfaceContainer,
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(i == 0 ? outer : inner),
                            bottom: Radius.circular(
                              i == pkg.entries.length - 1 ? outer : inner,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final p in pkg.entries[i].paragraphs)
                                Padding(
                                  padding: EdgeInsetsDirectional.only(
                                    start: (p.indent * 12.0).clamp(0.0, 48.0),
                                    bottom: AppSpacing.sm,
                                  ),
                                  child: SelectableText(
                                    p.text,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: scheme.onSurface,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: fullText));
                      HapticService.tap();
                      AppToast.showSuccess(
                        sheetContext,
                        MaterialLocalizations.of(sheetContext).copyButtonLabel,
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(
                      MaterialLocalizations.of(sheetContext).copyButtonLabel,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<_PackageLicenses> items = _filteredPackages;
    final double outer = SettingsSection.outerRadius(context);
    final double inner = SettingsSection.innerRadius(context);
    final EdgeInsets safe = MediaQuery.paddingOf(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double gutter = SettingsShell.gutterFor(constraints);
        return SettingsShell(
          title: l.aboutThirdPartyLicensesTitle,
          hero: SettingsHeroCard(
            trailing: !_loading && _error == null
                ? DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.secondaryContainer,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: AppRadii.of(context).fullRadius,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm + 2,
                        vertical: 4,
                      ),
                      child: Text(
                        '${_packages.length}',
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                : null,
            child: Row(
              children: [
                M3Container(
                  Shapes.c9_sided_cookie,
                  width: 56,
                  height: 56,
                  color: scheme.primaryContainer,
                  child: Center(
                    child: SvgPicture.asset(
                      'assets/svg/niosmess_logo_tintable.svg',
                      width: 28,
                      height: 28,
                      colorFilter: ColorFilter.mode(
                        scheme.onPrimaryContainer,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.appName,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        BuildInfo.fullVersion,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l.aboutThirdPartyLicensesSubtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          sliversAfter: [
            if (!_loading && _error == null && items.isNotEmpty)
              SliverPadding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  gutter + safe.left,
                  0,
                  gutter + safe.right,
                  AppSpacing.xxl + safe.bottom,
                ),
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (BuildContext context, int index) {
                    final _PackageLicenses pkg = items[index];
                    final bool isFirst = index == 0;
                    final bool isLast = index == items.length - 1;
                    final BorderRadius radius = BorderRadius.vertical(
                      top: Radius.circular(isFirst ? outer : inner),
                      bottom: Radius.circular(isLast ? outer : inner),
                    );
                    final RoundedSuperellipseBorder shape =
                        RoundedSuperellipseBorder(borderRadius: radius);

                    return Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
                      child: Material(
                        color: scheme.surfaceContainer,
                        shape: shape,
                        clipBehavior: Clip.none,
                        child: InkWell(
                          customBorder: shape,
                          onTap: () => _openPackage(pkg),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: AppHeights.lg,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                                vertical: AppSpacing.md,
                              ),
                              child: Row(
                                children: [
                                  DecoratedBox(
                                    decoration: ShapeDecoration(
                                      color: scheme.surfaceContainerHigh,
                                      shape: AppRadii.superellipse(
                                        AppRadii.of(context).md,
                                      ),
                                    ),
                                    child: SizedBox.square(
                                      dimension: AppHeights.sm,
                                      child: Icon(
                                        Icons.inventory_2_outlined,
                                        size: 20,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Text(
                                      pkg.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodyLarge?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  DecoratedBox(
                                    decoration: ShapeDecoration(
                                      color: scheme.surfaceContainerHighest,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm + 2,
                                        vertical: 3,
                                      ),
                                      child: Text(
                                        '${pkg.entries.length}',
                                        style: textTheme.labelMedium?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
          children: [
            SearchBar(
              controller: _searchController,
              hintText: l.commonSearch,
              leading: Icon(
                Icons.search_rounded,
                color: scheme.onSurfaceVariant,
              ),
              trailing: [
                if (_query.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip:
                        MaterialLocalizations.of(context).deleteButtonTooltip,
                    onPressed: () {
                      _searchController.clear();
                      HapticService.tap();
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_loading)
              const SettingsSection(children: [SettingsSkeleton(rows: 6)])
            else if (_error != null)
              SettingsErrorSection(
                title: l.commonError,
                message: '$_error',
                onRetry: _loadLicenses,
              )
            else if (items.isEmpty)
              EmptyStateWidget(
                compact: true,
                icon: Icons.search_off_rounded,
                title: l.commonSearch,
                subtitle: _query.isEmpty ? null : _query,
              ),
          ],
        );
      },
    );
  }
}
