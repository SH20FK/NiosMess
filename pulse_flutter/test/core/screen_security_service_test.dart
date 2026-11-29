// Tests for the ref-counted secure flag in
// `lib/core/utils/screen_security_service.dart` (N-24).
//
// The platform API is one boolean on one window, so these tests pin what the
// raw pair could not do:
//   1. Two screens (owners) share one raised bit; the first release leaves it
//      up, the last release lowers it — exactly once.
//   2. Duplicate acquire / duplicate release from the same owner (a screen and
//      its lifecycle both asking) do not reach the platform twice.
//   3. A release for a token that was never held cannot lower the bit a live
//      screen still needs.
//   4. The newest state wins when acquire and release overlap in one frame.
//   5. A platform without the handler (iOS/desktop/web) is swallowed.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/utils/screen_security_service.dart';

const MethodChannel _securityChannel = MethodChannel(
  'com.niosmess.pulse/security',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<bool> flags;

  setUp(() {
    ScreenSecurityService.reset();
    flags = <bool>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_securityChannel, (MethodCall call) async {
          if (call.method == 'setSecureFlag') {
            flags.add(call.arguments as bool);
          }
          return null;
        });
  });

  tearDown(() {
    ScreenSecurityService.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_securityChannel, null);
  });

  group('owners', () {
    test(
      'two overlapping screens keep one flag until the last release',
      () async {
        final ScreenSecurityOwner first = ScreenSecurityOwner();
        final ScreenSecurityOwner second = ScreenSecurityOwner();

        await ScreenSecurityService.acquire(first);
        expect(flags, <bool>[true]);
        expect(ScreenSecurityService.isSecure, isTrue);
        expect(ScreenSecurityService.ownerCount, 1);

        await ScreenSecurityService.acquire(second);
        expect(flags, <bool>[
          true,
        ], reason: 'the hint is already raised: no second platform call');
        expect(ScreenSecurityService.ownerCount, 2);

        await ScreenSecurityService.release(first);
        expect(flags, <bool>[
          true,
        ], reason: 'the second chat is still on screen');
        expect(ScreenSecurityService.isSecure, isTrue);

        await ScreenSecurityService.release(second);
        expect(flags, <bool>[true, false]);
        expect(ScreenSecurityService.isSecure, isFalse);
        expect(ScreenSecurityService.ownerCount, 0);
      },
    );

    test(
      'double acquire and double release from one owner are no-ops',
      () async {
        final ScreenSecurityOwner owner = ScreenSecurityOwner();

        await ScreenSecurityService.acquire(owner);
        await ScreenSecurityService.acquire(owner);
        expect(flags, <bool>[true]);
        expect(ScreenSecurityService.ownerCount, 1);

        await ScreenSecurityService.release(owner);
        await ScreenSecurityService.release(owner);
        expect(flags, <bool>[true, false]);
        expect(ScreenSecurityService.ownerCount, 0);
      },
    );

    test('a stale release cannot lower a flag another owner holds', () async {
      final ScreenSecurityOwner live = ScreenSecurityOwner();
      final ScreenSecurityOwner disposed = ScreenSecurityOwner();
      await ScreenSecurityService.acquire(live);

      await ScreenSecurityService.release(disposed);
      expect(flags, <bool>[true]);
      expect(ScreenSecurityService.isSecure, isTrue);

      await ScreenSecurityService.release(live);
      expect(flags, <bool>[true, false]);
    });

    test('a fresh owner can re-raise the flag after everyone left', () async {
      final ScreenSecurityOwner first = ScreenSecurityOwner();
      await ScreenSecurityService.acquire(first);
      await ScreenSecurityService.release(first);

      final ScreenSecurityOwner second = ScreenSecurityOwner();
      await ScreenSecurityService.acquire(second);
      expect(flags, <bool>[true, false, true]);

      await ScreenSecurityService.release(second);
      expect(flags, <bool>[true, false, true, false]);
    });

    test('tokens are distinct objects even when created back to back', () {
      expect(ScreenSecurityOwner(), isNot(same(ScreenSecurityOwner())));
    });
  });

  group('ordering', () {
    test(
      'acquire and release in the same frame cancel out untouched',
      () async {
        final ScreenSecurityOwner owner = ScreenSecurityOwner();

        final Future<void> raised = ScreenSecurityService.acquire(owner);
        final Future<void> lowered = ScreenSecurityService.release(owner);
        await Future.wait(<Future<void>>[raised, lowered]);

        // Both mutations happen before the first queued channel call runs, so
        // the platform never sees a raise it would immediately have to undo.
        expect(flags, isEmpty);
        expect(ScreenSecurityService.isSecure, isFalse);
      },
    );

    test(
      'duplicate acquires and a release settle on the lowered state',
      () async {
        final ScreenSecurityOwner owner = ScreenSecurityOwner();

        ScreenSecurityService.acquire(owner);
        ScreenSecurityService.acquire(owner);
        ScreenSecurityService.release(owner);
        await ScreenSecurityService.settled;

        expect(flags, isEmpty);
        expect(ScreenSecurityService.isSecure, isFalse);
      },
    );

    test('a raise followed by a release across awaits is one pair', () async {
      final ScreenSecurityOwner owner = ScreenSecurityOwner();

      await ScreenSecurityService.acquire(owner);
      expect(flags, <bool>[true]);

      await ScreenSecurityService.release(owner);
      expect(flags, <bool>[true, false]);
    });
  });

  group('platform bridge', () {
    test(
      'a missing handler is swallowed and does not poison later calls',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_securityChannel, null);

        final ScreenSecurityOwner owner = ScreenSecurityOwner();
        await expectLater(ScreenSecurityService.acquire(owner), completes);
        expect(ScreenSecurityService.isSecure, isTrue);

        // The applied state was never recorded, so a later successful channel
        // must still receive the raise.
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_securityChannel, (
              MethodCall call,
            ) async {
              if (call.method == 'setSecureFlag') {
                flags.add(call.arguments as bool);
              }
              return null;
            });

        final ScreenSecurityOwner second = ScreenSecurityOwner();
        await ScreenSecurityService.acquire(second);
        expect(flags, <bool>[true]);

        await ScreenSecurityService.release(owner);
        await ScreenSecurityService.release(second);
        expect(flags, <bool>[true, false]);
      },
    );
  });
}
