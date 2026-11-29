import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pulse_flutter/core/utils/app_time.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';
import 'package:pulse_flutter/models/api/profile_model.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';

/// The summary the server sends today: no `created_at` until the backend
/// patch from `backend_changes/public_registration_date` is deployed.
Map<String, dynamic> _summary([Map<String, dynamic> extra = const {}]) {
  return <String, dynamic>{
    'id': 7,
    'username': 'alex',
    'display_name': 'Alex',
    ...extra,
  };
}

void main() {
  setUpAll(() {
    initializeDateFormatting('en');
    initializeDateFormatting('ru');
  });

  // `AppTimeSettings` is static, so every test puts it back to the app default.
  tearDown(() {
    AppTimeSettings.configure(
      localeCode: 'en',
      timeZoneMode: AppTimeZoneMode.auto,
      timeZoneId: null,
    );
  });

  group('Public profile registration date', () {
    test('created_at without an offset is read as UTC', () {
      final ApiProfile profile = ApiProfile.fromJson(
        _summary(<String, dynamic>{'created_at': '2026-11-29 20:30:00'}),
      );

      expect(profile.createdAt, DateTime.utc(2026, 11, 29, 20, 30));
      expect(profile.createdAt!.isUtc, isTrue);
    });

    test('created_at with an explicit offset keeps the instant', () {
      final ApiProfile zulu = ApiProfile.fromJson(
        _summary(<String, dynamic>{'created_at': '2026-11-29T20:30:00Z'}),
      );
      final ApiProfile offset = ApiProfile.fromJson(
        _summary(<String, dynamic>{'created_at': '2026-11-29T20:30:00+03:00'}),
      );

      expect(zulu.createdAt, DateTime.utc(2026, 11, 29, 20, 30));
      expect(offset.createdAt, DateTime.utc(2026, 11, 29, 17, 30));
    });

    test('a profile without created_at renders no date', () {
      final ApiProfile profile = ApiProfile.fromJson(_summary());

      expect(profile.createdAt, isNull);
      expect(profile.toJson().containsKey('created_at'), isFalse);
    });

    test('the cached profile keeps the registration instant', () {
      final DateTime instant = DateTime.utc(2026, 11, 29, 20, 30);
      final ApiProfile fresh = ApiProfile.fromJson(
        _summary(<String, dynamic>{'created_at': '2026-11-29 20:30:00'}),
      );
      final ApiProfile cached = ApiProfile.fromJson(fresh.toJson());

      expect(cached.createdAt, instant);
      expect(cached.createdAt!.isUtc, isTrue);
      expect(fresh.copyWith(bio: 'new').createdAt, instant);
    });

    test('the card shows the calendar day of the chosen time zone', () {
      final ApiProfile profile = ApiProfile.fromJson(
        _summary(<String, dynamic>{'created_at': '2026-11-29 20:30:00'}),
      );

      AppTimeSettings.configure(
        localeCode: 'ru',
        timeZoneMode: AppTimeZoneMode.manual,
        timeZoneId: 'Asia/Vladivostok',
      );
      final DateTime east = AppTimeSettings.resolve(profile.createdAt!);
      expect(east.day, 30);
      expect(east.month, 11);
      expect(
        formatProfileCalendarDate(profile.createdAt!, localeCode: 'ru'),
        allOf(contains('30'), contains('ноября'), contains('2026')),
      );

      AppTimeSettings.configure(
        localeCode: 'ru',
        timeZoneMode: AppTimeZoneMode.manual,
        timeZoneId: 'UTC',
      );
      final DateTime utc = AppTimeSettings.resolve(profile.createdAt!);
      expect(utc.day, 29);
      expect(
        formatProfileCalendarDate(profile.createdAt!, localeCode: 'ru'),
        allOf(contains('29'), contains('ноября')),
      );
    });

    test('automatic mode formats the local calendar day', () {
      final ApiProfile profile = ApiProfile.fromJson(
        _summary(<String, dynamic>{'created_at': '2026-11-29 20:30:00'}),
      );
      final DateTime local = profile.createdAt!.toLocal();

      expect(
        formatProfileCalendarDate(profile.createdAt!),
        formatProfileCalendarDate(local, localeCode: 'en'),
      );
    });
  });
}
