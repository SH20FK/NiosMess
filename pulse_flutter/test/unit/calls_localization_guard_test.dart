import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/l10n/app_localizations_en.dart';
import 'package:pulse_flutter/l10n/app_localizations_ru.dart';
import 'package:universal_io/io.dart';

/// Guards N44: call UI must be localized through `context.l10n`, and every
/// call key must actually carry a Russian translation in the `ru` catalog.
void main() {
  group('Calls localization guard', () {
    final RegExp cyrillic = RegExp(r'[\u0400-\u04FF]');

    test('call UI has no hardcoded Cyrillic string literals', () {
      final List<Directory> scopes = <Directory>[
        Directory('lib/screens/calls'),
        Directory('lib/widgets/calls'),
        Directory('lib/services/calls'),
      ];
      final List<String> violations = <String>[];

      for (final Directory scope in scopes) {
        if (!scope.existsSync()) continue;
        for (final FileSystemEntity entity in scope.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final String relPath = entity.path
              .replaceAll('\\', '/')
              .replaceFirst(RegExp(r'^.*?lib/'), 'lib/');
          bool inBlockComment = false;
          final List<String> lines = entity.readAsLinesSync();
          for (int i = 0; i < lines.length; i++) {
            final String line = lines[i];
            final String trimmed = line.trimLeft();
            if (inBlockComment) {
              if (line.contains('*/')) inBlockComment = false;
              continue;
            }
            // Comments may quote specs, protocol notes and TODOs in Russian.
            if (trimmed.startsWith('//')) continue;
            if (trimmed.startsWith('/*')) {
              if (!trimmed.contains('*/')) inBlockComment = true;
              continue;
            }
            if (!cyrillic.hasMatch(line)) continue;
            violations.add('$relPath:${i + 1} → ${line.trim()}');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Call UI strings must come from context.l10n:\n'
            '${violations.join('\n')}',
      );
    });

    test('call l10n keys are translated in both ru and en', () {
      final AppLocalizationsEn en = AppLocalizationsEn();
      final AppLocalizationsRu ru = AppLocalizationsRu();

      final List<(String, String, String)> keys = <(String, String, String)>[
        (
          'callEstablishingSecureConnection',
          en.callEstablishingSecureConnection,
          ru.callEstablishingSecureConnection,
        ),
        ('callE2eeProtected', en.callE2eeProtected, ru.callE2eeProtected),
        (
          'callProtectedInTransit',
          en.callProtectedInTransit,
          ru.callProtectedInTransit,
        ),
        (
          'callSecurityCodeDtls',
          en.callSecurityCodeDtls,
          ru.callSecurityCodeDtls,
        ),
        ('callReconnecting', en.callReconnecting, ru.callReconnecting),
        ('callCalling', en.callCalling, ru.callCalling),
        ('callAlreadyInCall', en.callAlreadyInCall, ru.callAlreadyInCall),
        (
          'callGroupActiveCount',
          en.callGroupActiveCount(3),
          ru.callGroupActiveCount(3),
        ),
        ('callJoin', en.callJoin, ru.callJoin),
        ('callPeerFallback', en.callPeerFallback, ru.callPeerFallback),
        ('callScreenShare', en.callScreenShare, ru.callScreenShare),
        ('callStopScreenShare', en.callStopScreenShare, ru.callStopScreenShare),
        (
          'callScreenShareLoadFailed',
          en.callScreenShareLoadFailed,
          ru.callScreenShareLoadFailed,
        ),
        ('callVpnRelayOn', en.callVpnRelayOn, ru.callVpnRelayOn),
        ('callVpnRelayEnable', en.callVpnRelayEnable, ru.callVpnRelayEnable),
        ('callRaiseHand', en.callRaiseHand, ru.callRaiseHand),
        ('callLowerHand', en.callLowerHand, ru.callLowerHand),
        ('callHandRaisedBadge', en.callHandRaisedBadge, ru.callHandRaisedBadge),
        ('callYouRaisedHand', en.callYouRaisedHand, ru.callYouRaisedHand),
        ('callReaction', en.callReaction, ru.callReaction),
        ('callReactionLike', en.callReactionLike, ru.callReactionLike),
        ('callReactionHeart', en.callReactionHeart, ru.callReactionHeart),
        ('callReactionFire', en.callReactionFire, ru.callReactionFire),
        (
          'callReactionApplause',
          en.callReactionApplause,
          ru.callReactionApplause,
        ),
        ('callReactionLaugh', en.callReactionLaugh, ru.callReactionLaugh),
        ('callReactionShock', en.callReactionShock, ru.callReactionShock),
        ('callVoiceFilter', en.callVoiceFilter, ru.callVoiceFilter),
        (
          'callVideoQualityTitle',
          en.callVideoQualityTitle,
          ru.callVideoQualityTitle,
        ),
        (
          'callSendQualityLabel',
          en.callSendQualityLabel,
          ru.callSendQualityLabel,
        ),
        (
          'callReceiveQualityLabel',
          en.callReceiveQualityLabel,
          ru.callReceiveQualityLabel,
        ),
        ('callQualitySaving', en.callQualitySaving, ru.callQualitySaving),
        ('callQualityDefault', en.callQualityDefault, ru.callQualityDefault),
        ('callQualityAuto', en.callQualityAuto, ru.callQualityAuto),
        (
          'callQualityMinTraffic',
          en.callQualityMinTraffic,
          ru.callQualityMinTraffic,
        ),
        (
          'callComfortAndConnection',
          en.callComfortAndConnection,
          ru.callComfortAndConnection,
        ),
        (
          'callNoiseSuppression',
          en.callNoiseSuppression,
          ru.callNoiseSuppression,
        ),
        (
          'callEchoCancellation',
          en.callEchoCancellation,
          ru.callEchoCancellation,
        ),
        (
          'callAudioOnlyReceive',
          en.callAudioOnlyReceive,
          ru.callAudioOnlyReceive,
        ),
        (
          'callServerPresetLabel',
          en.callServerPresetLabel,
          ru.callServerPresetLabel,
        ),
        (
          'callServerPresetPlusLabel',
          en.callServerPresetPlusLabel,
          ru.callServerPresetPlusLabel,
        ),
        ('callServerNiosMess', en.callServerNiosMess, ru.callServerNiosMess),
        ('callServerOpenRelay', en.callServerOpenRelay, ru.callServerOpenRelay),
        ('callServerCustom', en.callServerCustom, ru.callServerCustom),
        (
          'callCustomServerAddress',
          en.callCustomServerAddress,
          ru.callCustomServerAddress,
        ),
        ('callTurnUsername', en.callTurnUsername, ru.callTurnUsername),
        ('callTurnPassword', en.callTurnPassword, ru.callTurnPassword),
        (
          'callVoiceFilterSelected',
          en.callVoiceFilterSelected('Robot'),
          ru.callVoiceFilterSelected('Robot'),
        ),
        (
          'callVoiceFilterInCall',
          en.callVoiceFilterInCall,
          ru.callVoiceFilterInCall,
        ),
      ];

      for (final (String name, String enValue, String ruValue) in keys) {
        expect(enValue.trim(), isNotEmpty, reason: '$name is empty in en');
        expect(ruValue.trim(), isNotEmpty, reason: '$name is empty in ru');
        expect(
          cyrillic.hasMatch(ruValue),
          isTrue,
          reason: '$name has no Russian text in the ru catalog',
        );
        expect(
          cyrillic.hasMatch(enValue),
          isFalse,
          reason: '$name leaks Russian text into the en catalog',
        );
      }
    });
  });
}
