import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/domain/registration.dart';

void main() {
  group('normalizeRegistration (trap #20: one plate, one history)', () {
    test('ignores case, spaces and punctuation', () {
      const plates = <String>[
        'KA01AB1234',
        'KA 01 AB 1234',
        'ka-01-ab-1234',
        'Ka 01 Ab-1234 ',
      ];
      for (final p in plates) {
        expect(normalizeRegistration(p), 'KA01AB1234', reason: p);
      }
    });

    test(
      'sameRegistration matches look-alikes and rejects real differences',
      () {
        expect(sameRegistration('KA 01 AB 1234', 'ka01ab1234'), isTrue);
        expect(sameRegistration('KA01AB1234', 'KA01AB1235'), isFalse);
      },
    );

    test('tidyRegistration collapses whitespace and upper-cases', () {
      expect(tidyRegistration('  ka01   ab 1234 '), 'KA01 AB 1234');
    });
  });
}
