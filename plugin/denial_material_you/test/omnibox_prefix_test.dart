import 'package:denial_material_you/src/omnibox/omnibox_models.dart';
import 'package:denial_material_you/src/omnibox/omnibox_router.dart';
import 'package:test/test.dart';

void main() {
  group('parseOmniboxPrefix', () {
    test('a bare letter stays a normal search', () {
      for (final q in ['f', 'w', 'cb', 'fi', 'wa']) {
        final r = parseOmniboxPrefix(q);
        expect(r.mode, OmniboxMode.unified, reason: q);
        expect(r.query, q);
      }
    });

    test('"w " switches to windows', () {
      final r = parseOmniboxPrefix('w firefox');
      expect(r.mode, OmniboxMode.windows);
      expect(r.query, 'firefox');
    });

    test('no prefix leads to an empty clipboard or files view', () {
      for (final q in ['cb foo', 'f foo', '/usr', '~/Documents']) {
        expect(parseOmniboxPrefix(q).mode, OmniboxMode.unified, reason: q);
      }
    });

    test('= and : still route to calculator and emoji', () {
      expect(parseOmniboxPrefix('=2+2').mode, OmniboxMode.calculator);
      expect(parseOmniboxPrefix(':smile').mode, OmniboxMode.emoji);
    });
  });
}
