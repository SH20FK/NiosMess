import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/services/app_url_launcher.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/widgets/empty_state_widget.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

enum LegalDocType { privacy, tos, consent }

class LegalViewerScreen extends ConsumerStatefulWidget {
  const LegalViewerScreen({
    required this.docType,
    this.initialContent,
    super.key,
  });

  final LegalDocType docType;
  final String? initialContent;

  @override
  ConsumerState<LegalViewerScreen> createState() => _LegalViewerScreenState();
}

class _LegalViewerScreenState extends ConsumerState<LegalViewerScreen> {
  String _rawContent = '';
  bool _loading = true;
  String? _loadError;
  _ParsedLegalDoc? _parsedDoc;
  String? _parsedLocale;
  final TextEditingController _searchController = TextEditingController();
  final Map<int, GlobalKey> _sectionKeys = <int, GlobalKey>{};
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];
  bool _searchActive = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialContent != null) {
      _rawContent = widget.initialContent!;
      _loading = false;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadContent();
        }
      });
    }
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String localeCode =
        Localizations.maybeLocaleOf(context)?.languageCode ?? 'ru';
    if (!_loading &&
        _loadError == null &&
        _rawContent.isNotEmpty &&
        (_parsedDoc == null || _parsedLocale != localeCode)) {
      _parsedLocale = localeCode;
      _parsedDoc = _parseDoc(_rawContent, localeCode: localeCode);
    }
  }

  @override
  void dispose() {
    _clearRecognizers();
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _clearRecognizers() {
    for (final TapGestureRecognizer recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  void _onSearchChanged() {
    final String next = _searchController.text.trim().toLowerCase();
    if (next != _searchQuery) {
      setState(() => _searchQuery = next);
    }
  }

  Future<void> _loadContent() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    String assetPath;
    try {
      final String locale =
          Localizations.maybeLocaleOf(context)?.languageCode ?? 'ru';
      switch (widget.docType) {
        case LegalDocType.privacy:
          assetPath = 'assets/legal/Privacy.txt';
          break;
        case LegalDocType.tos:
          assetPath = 'assets/legal/ToS.txt';
          break;
        case LegalDocType.consent:
          assetPath = locale == 'ru'
              ? 'assets/legal/Consent_RU.txt'
              : 'assets/legal/Consent_EN.txt';
          break;
      }
      final String text = await rootBundle.loadString(assetPath);
      if (!mounted) return;
      final String activeLocale =
          Localizations.maybeLocaleOf(context)?.languageCode ?? locale;
      setState(() {
        _rawContent = text;
        _parsedLocale = activeLocale;
        _parsedDoc = _parseDoc(text, localeCode: activeLocale);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = '$e';
        _parsedDoc = null;
        _loading = false;
      });
    }
  }

  /// Splits bilingual legal assets (`# English ...` followed by `# Русский ...`)
  /// so the user reads the document in their active locale instead of both
  /// languages concatenated. Single-language assets and test fixtures pass
  /// through unchanged.
  String _selectLocaleBlock(String text, {required String localeCode}) {
    final List<String> blocks = text.trim().split(RegExp(r'\n(?=#\s+[^#])'));
    if (blocks.length < 2) return text;

    final RegExp cyrillic = RegExp(r'[А-Яа-яЁё]');
    if (localeCode == 'ru') {
      return blocks.firstWhere(
        (String b) => cyrillic.hasMatch(b.split('\n').first),
        orElse: () => blocks.last,
      );
    }
    return blocks.firstWhere(
      (String b) => !cyrillic.hasMatch(b.split('\n').first),
      orElse: () => blocks.first,
    );
  }

  _ParsedLegalDoc _parseDoc(String text, {required String localeCode}) {
    final String scopedText = _selectLocaleBlock(text, localeCode: localeCode);
    final List<String> rawLines = scopedText.split('\n');
    String title = '';
    String? effectiveDate;
    final List<String> preamble = <String>[];
    final List<_LegalSection> sections = <_LegalSection>[];
    final List<String> closingNotes = <String>[];

    int lineIndex = 0;
    while (lineIndex < rawLines.length && rawLines[lineIndex].trim().isEmpty) {
      lineIndex++;
    }
    if (lineIndex < rawLines.length) {
      title = rawLines[lineIndex]
          .replaceFirst(RegExp(r'^#+\s*'), '')
          .replaceAll('*', '')
          .trim();
      lineIndex++;
    }

    // Matches numbered headings ("1. Section", "## 1. Section") and unnumbered
    // Markdown H2 headings ("## Data and purposes").
    final RegExp numberedSectionRegex = RegExp(r'^(?:##\s+)?(\d+)\.\s+(.*)');
    final RegExp h2SectionRegex = RegExp(r'^##\s+(.+)');
    bool inPreamble = true;
    _LegalSection? currentSection;
    int autoNumber = 0;

    for (; lineIndex < rawLines.length; lineIndex++) {
      final String line = rawLines[lineIndex].trim();
      if (line.isEmpty) continue;

      final String lower = line.toLowerCase();
      if (lower.contains('effective date:') ||
          lower.contains('last updated:') ||
          lower.contains('version dated') ||
          lower.contains('редакция от') ||
          lower.contains('дата вступления в силу:')) {
        effectiveDate = line.replaceAll('*', '').trim();
        continue;
      }

      final Match? numberedMatch = numberedSectionRegex.firstMatch(line);
      final Match? h2Match =
          numberedMatch == null ? h2SectionRegex.firstMatch(line) : null;
      if (numberedMatch != null || h2Match != null) {
        inPreamble = false;
        if (currentSection != null) {
          sections.add(currentSection);
        }
        autoNumber += 1;
        final String number =
            numberedMatch != null ? numberedMatch.group(1)! : '$autoNumber';
        final String rawSectionTitle =
            numberedMatch != null ? numberedMatch.group(2)! : h2Match!.group(1)!;
        final String cleanTitle = rawSectionTitle.replaceAll('*', '').trim();
        currentSection = _LegalSection(
          number: number,
          title: cleanTitle,
          paragraphs: <String>[],
          category: _detectCategory(cleanTitle),
        );
        continue;
      }

      if (inPreamble) {
        preamble.add(line);
      } else if (currentSection != null) {
        if (line.startsWith('Настоящим я подтверждаю') ||
            line.startsWith('I hereby confirm')) {
          sections.add(currentSection);
          currentSection = null;
          closingNotes.add(line);
        } else {
          currentSection.paragraphs.add(line);
        }
      } else {
        closingNotes.add(line);
      }
    }

    if (currentSection != null) {
      sections.add(currentSection);
    }

    final int words = scopedText.split(RegExp(r'\s+')).length;
    final int readMinutes = math.max(1, (words / 170).ceil());

    return _ParsedLegalDoc(
      title: title,
      effectiveDate: effectiveDate,
      readingTimeMinutes: readMinutes,
      preamble: preamble,
      sections: sections,
      closingNotes: closingNotes,
    );
  }

  String get _screenTitle {
    switch (widget.docType) {
      case LegalDocType.privacy:
        return context.l10n.legalPrivacyTitle;
      case LegalDocType.tos:
        return context.l10n.legalToSTitle;
      case LegalDocType.consent:
        return context.l10n.legalConsentTitle;
    }
  }

  IconData get _docIcon {
    switch (widget.docType) {
      case LegalDocType.privacy:
        return Icons.shield_outlined;
      case LegalDocType.tos:
        return Icons.gavel_rounded;
      case LegalDocType.consent:
        return Icons.verified_user_outlined;
    }
  }

  void _scrollToSection(int index) {
    HapticService.selection();
    final GlobalKey? key = _sectionKeys[index];
    if (key != null && key.currentContext != null) {
      Scrollable.ensureVisible(
        key.currentContext!,
        duration: context.motionDuration(M3Durations.medium4),
        curve: M3SpringCurves.expressiveStandard,
        alignment: 0.08,
      );
    }
  }

  void _copyDocument() {
    final String localeCode =
        _parsedLocale ??
        (Localizations.maybeLocaleOf(context)?.languageCode ?? 'ru');
    final String textToCopy = _selectLocaleBlock(
      _rawContent,
      localeCode: localeCode,
    );
    Clipboard.setData(ClipboardData(text: textToCopy));
    HapticService.lightImpact();
    AppToast.showSuccess(
      context,
      context.l10n.legalDocCopied,
    );
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final l = context.l10n;

    final List<int> matchingIndices = <int>[
      if (_parsedDoc != null)
        for (int i = 0; i < _parsedDoc!.sections.length; i++)
          if (_searchQuery.isEmpty ||
              _parsedDoc!.sections[i].title
                  .toLowerCase()
                  .contains(_searchQuery) ||
              _parsedDoc!.sections[i].paragraphs
                  .any((String p) => p.toLowerCase().contains(_searchQuery)))
            i,
    ];

    return Column(
      children: [
        Expanded(
          child: SettingsShell(
            title: _screenTitle,
            actions: [
              IconButton.filledTonal(
                icon: Icon(
                  _searchActive ? Icons.close_rounded : Icons.search_rounded,
                ),
                tooltip: _searchActive
                    ? l.legalCloseSearch
                    : l.legalSearchInDoc,
                onPressed: () {
                  HapticService.tap();
                  setState(() {
                    _searchActive = !_searchActive;
                    if (!_searchActive) {
                      _searchController.clear();
                      _searchQuery = '';
                    }
                  });
                },
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton.filledTonal(
                icon: const Icon(Icons.copy_rounded),
                tooltip: l.legalCopyText,
                onPressed: _rawContent.isEmpty ? null : _copyDocument,
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            hero: (!_loading && _parsedDoc != null)
                ? _buildHeroHeader(scheme, textTheme)
                : null,
            children: [
              if (_searchActive) ...[
                SearchBar(
                  controller: _searchController,
                  autoFocus: true,
                  hintText: l.legalSearchHint,
                  leading: Icon(
                    Icons.search_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                  trailing: [
                    if (_searchQuery.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).deleteButtonTooltip,
                        onPressed: () {
                          _searchController.clear();
                          HapticService.tap();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (_loading)
                const SettingsSection(children: [SettingsSkeleton(rows: 5)])
              else if (_loadError != null || _parsedDoc == null)
                SettingsErrorSection(
                  title: l.commonError,
                  message: _loadError ?? l.legalLoadFailed,
                  onRetry: widget.initialContent == null ? _loadContent : null,
                )
              else ...[
                if (_searchQuery.isEmpty &&
                    _parsedDoc!.sections.isNotEmpty) ...[
                  _buildSectionChipsBar(scheme, textTheme),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (_parsedDoc!.preamble.isNotEmpty && _searchQuery.isEmpty) ...[
                  _buildPreambleCard(scheme, textTheme),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (_parsedDoc!.sections.isNotEmpty && matchingIndices.isEmpty)
                  EmptyStateWidget(
                    compact: true,
                    icon: Icons.search_off_rounded,
                    title: l.commonSearch,
                    subtitle: _searchQuery,
                  )
                else
                  for (final int i in matchingIndices) ...[
                    Padding(
                      key: _sectionKeys.putIfAbsent(i, () => GlobalKey()),
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      child: _buildSectionCard(
                        _parsedDoc!.sections[i],
                        scheme,
                        textTheme,
                      ),
                    ),
                  ],
                if (_parsedDoc!.closingNotes.isNotEmpty &&
                    _searchQuery.isEmpty)
                  _buildClosingNotesCard(scheme, textTheme),
              ],
            ],
          ),
        ),
        _buildBottomConfirmBar(scheme, textTheme),
      ],
    );
  }

  Widget _buildHeroHeader(
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    final AppLocalizations l = context.l10n;
    return SettingsHeroCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.primaryContainer,
                  shape: AppRadii.superellipse(AppRadii.of(context).lg),
                ),
                child: SizedBox.square(
                  dimension: 52,
                  child: Center(
                    child: Icon(
                      _docIcon,
                      size: 26,
                      color: scheme.onPrimaryContainer,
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
                      _parsedDoc?.title.isNotEmpty == true
                          ? _parsedDoc!.title
                          : _screenTitle,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.legalOfficialDoc,
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (_parsedDoc?.effectiveDate != null)
                _buildInfoBadge(
                  icon: Icons.calendar_today_rounded,
                  label: _parsedDoc!.effectiveDate!,
                  scheme: scheme,
                  textTheme: textTheme,
                ),
              _buildInfoBadge(
                icon: Icons.schedule_rounded,
                label: l.legalReadingTime(_parsedDoc?.readingTimeMinutes ?? 2),
                scheme: scheme,
                textTheme: textTheme,
              ),
              if (_parsedDoc != null && _parsedDoc!.sections.isNotEmpty)
                _buildInfoBadge(
                  icon: Icons.format_list_numbered_rounded,
                  label: l.legalSectionsCount(_parsedDoc!.sections.length),
                  scheme: scheme,
                  textTheme: textTheme,
                ),
              _buildInfoBadge(
                icon: Icons.verified_rounded,
                label: 'GDPR & E2EE Verified',
                scheme: scheme,
                textTheme: textTheme,
                isAccent: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBadge({
    required IconData icon,
    required String label,
    required ColorScheme scheme,
    required TextTheme textTheme,
    bool isAccent = false,
  }) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: isAccent
            ? scheme.primaryContainer
            : scheme.surfaceContainerHigh,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isAccent
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: isAccent
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionChipsBar(ColorScheme scheme, TextTheme textTheme) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _parsedDoc!.sections.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (BuildContext context, int index) {
          final _LegalSection section = _parsedDoc!.sections[index];
          final bool isSpecial = section.isSecurity;
          return ActionChip(
            avatar: CircleAvatar(
              radius: 10,
              backgroundColor:
                  isSpecial ? scheme.primary : scheme.primaryContainer,
              child: Text(
                section.number,
                style: textTheme.labelSmall?.copyWith(
                  color: isSpecial
                      ? scheme.onPrimary
                      : scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                ),
              ),
            ),
            label: Text(
              section.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
            backgroundColor: scheme.surfaceContainer,
            side: BorderSide(
              color: isSpecial
                  ? scheme.primary.withValues(alpha: 0.4)
                  : scheme.outlineVariant.withValues(alpha: 0.35),
            ),
            onPressed: () => _scrollToSection(index),
          );
        },
      ),
    );
  }

  Widget _buildPreambleCard(ColorScheme scheme, TextTheme textTheme) {
    final double outer = SettingsSection.outerRadius(context);
    return Material(
      color: scheme.surfaceContainer,
      shape: AppRadii.superellipse(outer),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg + 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _parsedDoc!.preamble.map((String p) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text.rich(
                TextSpan(
                  children: _parseMarkdownSpans(
                    p,
                    scheme: scheme,
                    textTheme: textTheme,
                  ),
                ),
                style: textTheme.bodyMedium?.copyWith(
                  height: 1.55,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSectionCard(
    _LegalSection section,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    final bool isSpecial = section.isSecurity;
    final bool isSanction = section.isSanctions;
    final double outer = SettingsSection.outerRadius(context);

    final Color cardBg = isSpecial
        ? scheme.primaryContainer.withValues(alpha: 0.22)
        : isSanction
            ? scheme.tertiaryContainer.withValues(alpha: 0.18)
            : scheme.surfaceContainer;

    return Material(
      color: cardBg,
      shape: AppRadii.superellipse(outer),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg + 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: isSpecial
                        ? scheme.primary
                        : isSanction
                            ? scheme.tertiary
                            : scheme.primaryContainer,
                    shape: AppRadii.superellipse(AppRadii.of(context).sm),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      section.number.padLeft(2, '0'),
                      style: textTheme.labelMedium?.copyWith(
                        color: isSpecial
                            ? scheme.onPrimary
                            : isSanction
                                ? scheme.onTertiary
                                : scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    section.title,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                Icon(
                  _categoryIcon(section.category),
                  size: 20,
                  color: isSpecial
                      ? scheme.primary
                      : isSanction
                          ? scheme.tertiary
                          : scheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            ...section.paragraphs.map(
              (String paragraph) => _buildParagraphItem(
                paragraph,
                section,
                scheme,
                textTheme,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildParagraphItem(
    String text,
    _LegalSection section,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    if (text.trim().isEmpty) return const SizedBox.shrink();

    final RegExp h3Regex = RegExp(r'^###\s+(\d+\.\d+)\.?\s*(.*)');
    final Match? h3Match = h3Regex.firstMatch(text);
    if (h3Match != null) {
      final String subNum = h3Match.group(1)!;
      final String subTitle = h3Match.group(2)!.replaceAll('*', '').trim();
      return _buildSubsectionHeader(subNum, subTitle, scheme, textTheme);
    }

    final RegExp h3PlainRegex = RegExp(r'^###\s+(.*)');
    final Match? h3PlainMatch = h3PlainRegex.firstMatch(text);
    if (h3PlainMatch != null) {
      final String subTitle = h3PlainMatch.group(1)!.replaceAll('*', '').trim();
      return _buildSubsectionHeader('', subTitle, scheme, textTheme);
    }

    final RegExp boldSubRegex = RegExp(
      r'^\*\*(\d+\.\d+)\.?\s*([^*]+)?\*\*\.?\s*(.*)',
    );
    final Match? boldSubMatch = boldSubRegex.firstMatch(text);
    if (boldSubMatch != null) {
      final String subNum = boldSubMatch.group(1)!;
      final String rawSubTitle = (boldSubMatch.group(2) ?? '').trim();
      final String subTitle = rawSubTitle.endsWith('.')
          ? rawSubTitle.substring(0, rawSubTitle.length - 1).trim()
          : rawSubTitle;
      final String body = boldSubMatch.group(3)!.trim();

      if (subTitle.isNotEmpty) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSubsectionHeader(subNum, subTitle, scheme, textTheme),
            if (body.isNotEmpty) _buildBodyParagraph(body, scheme, textTheme),
          ],
        );
      } else if (body.isNotEmpty) {
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.secondaryContainer.withValues(alpha: 0.7),
                  shape: AppRadii.xsSuperellipse(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  child: Text(
                    subNum,
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: _parseMarkdownSpans(
                      body,
                      scheme: scheme,
                      textTheme: textTheme,
                    ),
                  ),
                  style: textTheme.bodyMedium?.copyWith(
                    height: 1.55,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }

    if (text.startsWith('- ') || text.startsWith('* ')) {
      final String itemText = text.substring(2).trim();
      return Padding(
        padding: const EdgeInsets.only(left: 6, bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 10),
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primary,
                ),
              ),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: _parseMarkdownSpans(
                    itemText,
                    scheme: scheme,
                    textTheme: textTheme,
                  ),
                ),
                style: textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final RegExp defRegex = RegExp(
      r'^(?:\*\*)?([^*—–-]+?)(?:\*\*)?\s*([—–-])\s*(.+)',
    );
    final Match? defMatch = defRegex.firstMatch(text);
    if (defMatch != null && (section.isTerms || text.startsWith('**'))) {
      final String term = defMatch.group(1)!.trim();
      final String definition = defMatch.group(3)!.trim();
      return _buildDefinitionTile(term, definition, scheme, textTheme);
    }

    final RegExp topicRegex = RegExp(r'^\*\*([^*]+?)\.\*\*\s+(.+)');
    final Match? topicMatch = topicRegex.firstMatch(text);
    if (topicMatch != null) {
      final String topic = topicMatch.group(1)!.trim();
      final String body = topicMatch.group(2)!.trim();
      return _buildTopicItem(topic, body, scheme, textTheme);
    }

    final String lower = text.toLowerCase();
    final bool isCallout = text.startsWith('> ') ||
        lower.contains('important note') ||
        lower.contains('важное примечание') ||
        lower.contains('we do not record calls') ||
        lower.contains('do not send sensitive information to niosai') ||
        lower.contains('do not send to niosai anything') ||
        lower.contains('secret chat content cannot be recovered');

    if (isCallout) {
      final String cleanText =
          text.startsWith('> ') ? text.substring(2).trim() : text;
      final bool isShield = lower.contains('we do not record calls') ||
          lower.contains('secret chat') ||
          lower.contains('e2ee');

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Material(
          color: isShield
              ? scheme.primaryContainer.withValues(alpha: 0.35)
              : scheme.tertiaryContainer.withValues(alpha: 0.35),
          shape: AppRadii.lgSuperellipse(),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isShield ? Icons.shield_outlined : Icons.info_outline_rounded,
                  size: 20,
                  color: isShield ? scheme.primary : scheme.tertiary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: _parseMarkdownSpans(
                        cleanText,
                        scheme: scheme,
                        textTheme: textTheme,
                        boldPrimary: true,
                      ),
                    ),
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      height: 1.45,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final RegExp emailRegex = RegExp(
      r'([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})',
    );
    final Match? emailMatch = emailRegex.firstMatch(text);
    if (emailMatch != null &&
        (section.isContact ||
            lower.contains('contact') ||
            lower.contains('email') ||
            lower.contains('почт'))) {
      final String email = emailMatch.group(1)!;
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildBodyParagraph(text, scheme, textTheme),
            const SizedBox(height: 6),
            ActionChip(
              avatar: Icon(Icons.copy_rounded, size: 16, color: scheme.primary),
              label: Text(context.l10n.legalCopyEmail(email)),
              labelStyle: textTheme.labelMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
              backgroundColor: scheme.primaryContainer.withValues(alpha: 0.45),
              side: BorderSide(color: scheme.primary.withValues(alpha: 0.3)),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: email));
                HapticService.selection();
                AppToast.showSuccess(
                  context,
                  context.l10n.legalEmailCopied(email),
                );
              },
            ),
          ],
        ),
      );
    }

    return _buildBodyParagraph(text, scheme, textTheme);
  }

  Widget _buildSubsectionHeader(
    String number,
    String title,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (number.isNotEmpty) ...[
            DecoratedBox(
              decoration: ShapeDecoration(
                color: scheme.secondaryContainer.withValues(alpha: 0.8),
                shape: AppRadii.smSuperellipse(),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                child: Text(
                  number,
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          if (title.isNotEmpty)
            Expanded(
              child: Text(
                title,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.1,
                  color: scheme.onSurface,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDefinitionTile(
    String term,
    String definition,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.7),
        shape: AppRadii.lgSuperellipse(),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.bookmark_outline_rounded,
                    size: 16,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      term,
                      style: textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(
                  children: _parseMarkdownSpans(
                    definition,
                    scheme: scheme,
                    textTheme: textTheme,
                  ),
                ),
                style: textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopicItem(
    String topic,
    String body,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.secondary,
                ),
              ),
              Expanded(
                child: Text(
                  topic,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Text.rich(
              TextSpan(
                children: _parseMarkdownSpans(
                  body,
                  scheme: scheme,
                  textTheme: textTheme,
                ),
              ),
              style: textTheme.bodyMedium?.copyWith(
                height: 1.55,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyParagraph(
    String text,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text.rich(
        TextSpan(
          children: _parseMarkdownSpans(
            text,
            scheme: scheme,
            textTheme: textTheme,
          ),
        ),
        style: textTheme.bodyMedium?.copyWith(
          height: 1.55,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  List<InlineSpan> _parseMarkdownSpans(
    String text, {
    required ColorScheme scheme,
    required TextTheme textTheme,
    TextStyle? overrideStyle,
    bool boldPrimary = false,
  }) {
    final TextStyle baseStyle = overrideStyle ??
        textTheme.bodyMedium!.copyWith(
          color: scheme.onSurfaceVariant,
          height: 1.55,
        );
    final TextStyle boldStyle = baseStyle.copyWith(
      fontWeight: FontWeight.w700,
      color: boldPrimary ? scheme.primary : scheme.onSurface,
    );
    final TextStyle codeStyle = baseStyle.copyWith(
      fontFamily: 'monospace',
      fontWeight: FontWeight.w600,
      color: scheme.primary,
    );
    final TextStyle linkStyle = baseStyle.copyWith(
      color: scheme.primary,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: scheme.primary.withValues(alpha: 0.45),
    );

    final List<InlineSpan> spans = <InlineSpan>[];
    final RegExp regex = RegExp(
      r'\[([^\]]+)\]\(([^)]+)\)|\*\*(.+?)\*\*|`([^`]+)`|([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})',
    );

    int lastIndex = 0;
    for (final Match match in regex.allMatches(text)) {
      if (match.start > lastIndex) {
        spans.add(
          TextSpan(
            text: text.substring(lastIndex, match.start),
            style: baseStyle,
          ),
        );
      }
      if (match.group(1) != null && match.group(2) != null) {
        final String label = match.group(1)!;
        final String url = match.group(2)!;
        final TapGestureRecognizer recognizer = TapGestureRecognizer()
          ..onTap = () {
            HapticService.tap();
            AppUrlLauncher.openUrl(context, url);
          };
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: label,
            style: linkStyle,
            recognizer: recognizer,
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(TextSpan(text: match.group(3), style: boldStyle));
      } else if (match.group(4) != null) {
        spans.add(TextSpan(text: match.group(4), style: codeStyle));
      } else if (match.group(5) != null) {
        final String email = match.group(5)!;
        final TapGestureRecognizer recognizer = TapGestureRecognizer()
          ..onTap = () {
            HapticService.tap();
            AppUrlLauncher.openUrl(context, 'mailto:$email');
          };
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: email,
            style: linkStyle,
            recognizer: recognizer,
          ),
        );
      }
      lastIndex = match.end;
    }
    if (lastIndex < text.length) {
      spans.add(TextSpan(text: text.substring(lastIndex), style: baseStyle));
    }
    return spans;
  }

  Widget _buildClosingNotesCard(ColorScheme scheme, TextTheme textTheme) {
    final double outer = SettingsSection.outerRadius(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
      child: Material(
        color: scheme.surfaceContainerHigh,
        shape: AppRadii.superellipse(outer),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg + 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                size: 24,
                color: scheme.primary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _parsedDoc!.closingNotes.map((String note) {
                    return Text.rich(
                      TextSpan(
                        children: _parseMarkdownSpans(
                          note,
                          scheme: scheme,
                          textTheme: textTheme,
                        ),
                      ),
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                        color: scheme.onSurface,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomConfirmBar(
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    return Material(
      color: scheme.surfaceContainerLow,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.25),
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.center,
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: () {
                    HapticService.lightImpact();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: Text(
                    context.l10n.legalGotItClose,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ParsedLegalDoc {
  const _ParsedLegalDoc({
    required this.title,
    required this.effectiveDate,
    required this.readingTimeMinutes,
    required this.preamble,
    required this.sections,
    required this.closingNotes,
  });

  final String title;
  final String? effectiveDate;
  final int readingTimeMinutes;
  final List<String> preamble;
  final List<_LegalSection> sections;
  final List<String> closingNotes;
}

enum _SectionCategory {
  general,
  terms,
  security,
  sanctions,
  ai,
  payments,
  rights,
  contact,
}

_SectionCategory _detectCategory(String title) {
  final String t = title.toLowerCase();
  if (t.contains('security') ||
      t.contains('e2ee') ||
      t.contains('encrypt') ||
      t.contains('шифрован') ||
      t.contains('защита') ||
      t.contains('secret chat')) {
    return _SectionCategory.security;
  }
  if (t.contains('sanction') ||
      t.contains('spamblock') ||
      t.contains('freeze') ||
      t.contains('ban') ||
      t.contains('блокиров') ||
      t.contains('модерация') ||
      t.contains('enforcement') ||
      t.contains('acceptable use')) {
    return _SectionCategory.sanctions;
  }
  if (t.contains('ai') ||
      t.contains('assistant') ||
      t.contains('искусствен')) {
    return _SectionCategory.ai;
  }
  if (t.contains('payment') ||
      t.contains('subscription') ||
      t.contains('nios+') ||
      t.contains('оплат')) {
    return _SectionCategory.payments;
  }
  if (t.contains('right') ||
      t.contains('права') ||
      t.contains('consent') ||
      t.contains('согласи')) {
    return _SectionCategory.rights;
  }
  if (t.contains('contact') ||
      t.contains('контакт') ||
      t.contains('support')) {
    return _SectionCategory.contact;
  }
  if (t.contains('term') ||
      t.contains('definition') ||
      t.contains('термин') ||
      t.contains('определен')) {
    return _SectionCategory.terms;
  }
  return _SectionCategory.general;
}

IconData _categoryIcon(_SectionCategory category) {
  switch (category) {
    case _SectionCategory.security:
      return Icons.lock_outline_rounded;
    case _SectionCategory.sanctions:
      return Icons.gavel_rounded;
    case _SectionCategory.ai:
      return Icons.auto_awesome_rounded;
    case _SectionCategory.payments:
      return Icons.star_rounded;
    case _SectionCategory.rights:
      return Icons.verified_user_outlined;
    case _SectionCategory.contact:
      return Icons.alternate_email_rounded;
    case _SectionCategory.terms:
      return Icons.menu_book_rounded;
    case _SectionCategory.general:
      return Icons.article_outlined;
  }
}

class _LegalSection {
  const _LegalSection({
    required this.number,
    required this.title,
    required this.paragraphs,
    required this.category,
  });

  final String number;
  final String title;
  final List<String> paragraphs;
  final _SectionCategory category;

  bool get isSecurity => category == _SectionCategory.security;
  bool get isSanctions => category == _SectionCategory.sanctions;
  bool get isAi => category == _SectionCategory.ai;
  bool get isPayments => category == _SectionCategory.payments;
  bool get isRights => category == _SectionCategory.rights;
  bool get isContact => category == _SectionCategory.contact;
  bool get isTerms => category == _SectionCategory.terms;
}
