import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/constants/build_info.dart';
import 'package:pulse_flutter/services/update/app_update_service.dart';

void main() {
  final File changelog = File('assets/CHANGELOG.md');

  test(
    'every changelog entry is emoji-free and the newest version is first',
    () {
      final String text = changelog.readAsStringSync();
      final List<String> lines = const LineSplitter().convert(text);
      final List<String> versions = lines
          .where((String line) => line.startsWith('## ['))
          .map((String line) => line.substring(4, line.length - 1))
          .toList(growable: false);

      expect(versions, isNotEmpty);
      expect(versions.first, BuildInfo.version);
      expect(text, isNot(contains('<<<<<<<')));
      expect(text, isNot(contains('>>>>>>>')));
      expect(
        text,
        isNot(matches(RegExp(r'[\u{1F000}-\u{1FAFF}]', unicode: true))),
      );
    },
  );

  test('release parser returns only real version sections', () {
    final String text = changelog.readAsStringSync();
    final releases = AppUpdateService.parseAllReleases(text);

    expect(releases, isNotEmpty);
    expect(releases.first.version, BuildInfo.version);
    expect(releases.first.changes, isNotEmpty);
  });
}
