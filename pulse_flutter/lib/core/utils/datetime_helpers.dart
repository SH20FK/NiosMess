import 'package:intl/intl.dart';
import 'package:pulse_flutter/core/utils/app_time.dart';

final RegExp _tzOffsetPattern = RegExp(
  r'(?:[tT ].*)(?:[zZ]|[+-]\d\d(?::?\d\d)?)$',
);

String _twoDigits(int value) => value < 10 ? '0$value' : '$value';

String _fourDigits(int value) {
  if (value >= 1000) return '$value';
  if (value >= 100) return '0$value';
  if (value >= 10) return '00$value';
  return '000$value';
}

String _baseLocale(String raw) {
  final int underscore = raw.indexOf('_');
  final int hyphen = raw.indexOf('-');
  final int splitAt = underscore == -1
      ? hyphen
      : (hyphen == -1 ? underscore : (underscore < hyphen ? underscore : hyphen));
  return splitAt == -1 ? raw : raw.substring(0, splitAt);
}

DateTime parseApiDateTime(String? iso) {
  if (iso == null || iso.trim().isEmpty) {
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  final String value = iso.trim();
  final DateTime? parsed = DateTime.tryParse(value);
  if (parsed == null) {
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  if (_hasExplicitTimeZone(value)) return parsed.toUtc();
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
    parsed.millisecond,
    parsed.microsecond,
  );
}

DateTime? parseApiDateTimeNullable(String? iso) {
  if (iso == null || iso.trim().isEmpty) {
    return null;
  }
  final String value = iso.trim();
  final DateTime? parsed = DateTime.tryParse(value);
  if (parsed == null) {
    return null;
  }
  if (_hasExplicitTimeZone(value)) return parsed.toUtc();
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
    parsed.millisecond,
    parsed.microsecond,
  );
}

String formatRelativeTime(DateTime dateTime, {String? localeCode}) {
  final locale = _baseLocale(localeCode ?? AppTimeSettings.localeCode);
  if (dateTime.millisecondsSinceEpoch <= 0) return '--';

  final DateTime resolved = AppTimeSettings.resolve(dateTime);
  final DateTime now = AppTimeSettings.now();
  final Duration diff = now.difference(resolved);
  if (diff.isNegative) return _wordNow(locale);
  if (diff.inSeconds < 60) return _wordNow(locale);
  if (diff.inMinutes < 60) {
    return _minutesAgo(diff.inMinutes, locale);
  }

  final bool sameDay =
      resolved.year == now.year &&
      resolved.month == now.month &&
      resolved.day == now.day;
  if (sameDay) {
    return '${_twoDigits(resolved.hour)}:${_twoDigits(resolved.minute)}';
  }

  final DateTime yesterday = now.subtract(const Duration(days: 1));
  final bool isYesterday =
      resolved.year == yesterday.year &&
      resolved.month == yesterday.month &&
      resolved.day == yesterday.day;
  if (isYesterday) return _wordYesterday(locale);

  if (diff.inDays < 7) {
    return _daysAgo(diff.inDays, locale);
  }

  if (resolved.year == now.year) {
    return '${_twoDigits(resolved.day)}.${_twoDigits(resolved.month)}';
  }
  return '${_twoDigits(resolved.day)}.${_twoDigits(resolved.month)}.${_fourDigits(resolved.year)}';
}

String formatMessageTime(DateTime dateTime) {
  if (dateTime.millisecondsSinceEpoch <= 0) return '--:--';
  final DateTime resolved = AppTimeSettings.resolve(dateTime);
  return '${_twoDigits(resolved.hour)}:${_twoDigits(resolved.minute)}';
}

String formatFullDateTime(DateTime dateTime) {
  if (dateTime.millisecondsSinceEpoch <= 0) return '--';
  final DateTime resolved = AppTimeSettings.resolve(dateTime);
  return '${_twoDigits(resolved.day)}.${_twoDigits(resolved.month)}.${_fourDigits(resolved.year)} '
      '${_twoDigits(resolved.hour)}:${_twoDigits(resolved.minute)}';
}

/// A profile date ("registered on") is a calendar day, not an instant.
///
/// The server keeps timestamps in UTC while the user may have picked another
/// zone in settings, so resolve first: `2026-11-29T20:30Z` is 30 November in
/// Vladivostok and 29 November in UTC, and the day is what the card shows.
String formatProfileCalendarDate(DateTime dateTime, {String? localeCode}) {
  final String locale = _baseLocale(localeCode ?? AppTimeSettings.localeCode);
  return DateFormat.yMMMMd(locale).format(AppTimeSettings.resolve(dateTime));
}

/// Short unit words for relative timestamps.
///
/// This helper is imported by pure-Dart models (`message_model`, `call_models`)
/// and therefore must never import `package:flutter` — `dart test` runs those
/// models without `dart:ui`. The widget layer gets the same labels from the
/// `timeNow` / `timeYesterday` ARB keys, so keep both in sync.
class _RelativeTimeWords {
  const _RelativeTimeWords({
    required this.now,
    required this.yesterday,
    required this.minute,
    required this.day,
  });

  final String now;
  final String yesterday;
  final String minute;
  final String day;
}

/// `minute` / `day` carry their own separator: Russian needs a space before the
/// shortened unit ("7 мин"), English does not ("7m").
const Map<String, _RelativeTimeWords> _relativeTimeWords = {
  'ru': _RelativeTimeWords(
    now: 'сейчас',
    yesterday: 'вчера',
    minute: ' мин',
    day: ' д',
  ),
};

const _RelativeTimeWords _relativeTimeFallback = _RelativeTimeWords(
  now: 'now',
  yesterday: 'yesterday',
  minute: 'm',
  day: 'd',
);

_RelativeTimeWords _wordsFor(String locale) =>
    _relativeTimeWords[locale] ?? _relativeTimeFallback;

String _minutesAgo(int count, String locale) =>
    '$count${_wordsFor(locale).minute}';

String _daysAgo(int count, String locale) => '$count${_wordsFor(locale).day}';

String _wordNow(String locale) => _wordsFor(locale).now;

String _wordYesterday(String locale) => _wordsFor(locale).yesterday;

bool _hasExplicitTimeZone(String value) => _tzOffsetPattern.hasMatch(value);
