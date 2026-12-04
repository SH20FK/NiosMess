import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/models/nios_link_models.dart';
import 'package:pulse_flutter/services/nios_link_service.dart';

void main() {
  group('NiosLink Protocol Suite', () {
    test('Parse native nios://chat/<token>', () {
      final parsed = NiosLinkService.parseLink('nios://chat/nl_chat_abc123.def456');
      expect(parsed, isNotNull);
      expect(parsed!.type, equals(NiosLinkType.chat));
      expect(parsed.token, equals('nl_chat_abc123.def456'));
      expect(parsed.canonicalNativeUri, equals('nios://chat/nl_chat_abc123.def456'));
      expect(parsed.canonicalWebUrl, equals('https://ni-os.ru/l/c/nl_chat_abc123.def456'));
    });

    test('Parse native nios://device/pair/<token>', () {
      final parsed = NiosLinkService.parseLink('nios://device/pair/nl_pair_qr777.sig888');
      expect(parsed, isNotNull);
      expect(parsed!.type, equals(NiosLinkType.pair));
      expect(parsed.token, equals('nl_pair_qr777.sig888'));
      expect(parsed.canonicalNativeUri, equals('nios://device/pair/nl_pair_qr777.sig888'));
      expect(parsed.canonicalWebUrl, equals('https://ni-os.ru/l/pair/nl_pair_qr777.sig888'));
    });

    test('Parse native nios://message/<token>', () {
      final parsed = NiosLinkService.parseLink('nios://message/nl_msg_001.sig002');
      expect(parsed, isNotNull);
      expect(parsed!.type, equals(NiosLinkType.message));
      expect(parsed.token, equals('nl_msg_001.sig002'));
    });

    test('Parse native nios://file/<token>', () {
      final parsed = NiosLinkService.parseLink('nios://file/nl_file_doc.sig');
      expect(parsed, isNotNull);
      expect(parsed!.type, equals(NiosLinkType.file));
      expect(parsed.token, equals('nl_file_doc.sig'));
    });

    test('Parse native nios://transfer/<token>', () {
      final parsed = NiosLinkService.parseLink('nios://transfer/nl_tx_sess.sig');
      expect(parsed, isNotNull);
      expect(parsed!.type, equals(NiosLinkType.transfer));
    });

    test('Parse web fallback URLs on ni-os.ru', () {
      final wChat = NiosLinkService.parseLink('https://ni-os.ru/l/c/nl_chat_w1.sig');
      expect(wChat, isNotNull);
      expect(wChat!.type, equals(NiosLinkType.chat));
      expect(wChat.token, equals('nl_chat_w1.sig'));

      final wFile = NiosLinkService.parseLink('https://ni-os.ru/l/f/nl_file_w2.sig');
      expect(wFile, isNotNull);
      expect(wFile!.type, equals(NiosLinkType.file));
      expect(wFile.token, equals('nl_file_w2.sig'));

      final wPair = NiosLinkService.parseLink('https://ni-os.ru/l/pair/nl_pair_w3.sig');
      expect(wPair, isNotNull);
      expect(wPair!.type, equals(NiosLinkType.pair));
      expect(wPair.token, equals('nl_pair_w3.sig'));
    });

    test('Reject invalid or foreign links', () {
      expect(NiosLinkService.parseLink(''), isNull);
      expect(NiosLinkService.parseLink('https://google.com'), isNull);
      expect(NiosLinkService.parseLink('https://ni-os.ru/random_page'), isNull);
    });

    test('NiosLinkResolution model parsing', () {
      final resJson = <String, dynamic>{
        'status': 'valid',
        'token_type': 'chat',
        'target_type': 'chat',
        'target_id': '42',
        'chat': <String, dynamic>{'id': 42, 'title': 'Test Group'},
      };
      final resolution = NiosLinkResolution.fromJson(resJson);
      expect(resolution.status, equals('valid'));
      expect(resolution.chatId, equals(42));
      expect(resolution.tokenType, equals('chat'));
    });
  });
}
