import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('plainSeconds', () {
    test('very short reaction times read in tenths of a second', () {
      expect(plainSeconds(196), 'about 0.2 seconds');
      expect(plainSeconds(250), 'about 0.3 seconds');
      expect(plainSeconds(449), 'about 0.4 seconds');
    });

    test('under 10 seconds gives one decimal place', () {
      expect(plainSeconds(1506), 'about 1.5 seconds');
      expect(plainSeconds(1032), 'about 1 second');
      expect(plainSeconds(1046), 'about 1 second');
      expect(plainSeconds(2750), 'about 2.8 seconds');
      expect(plainSeconds(9940), 'about 9.9 seconds');
    });

    test('a whole number of seconds drops the ".0"', () {
      expect(plainSeconds(1000), 'about 1 second');
      expect(plainSeconds(2000), 'about 2 seconds');
      expect(plainSeconds(5020), 'about 5 seconds');
    });

    test('from 10 seconds gives whole seconds', () {
      expect(plainSeconds(9960), 'about 10 seconds');
      expect(plainSeconds(10000), 'about 10 seconds');
      expect(plainSeconds(12400), 'about 12 seconds');
      expect(plainSeconds(12600), 'about 13 seconds');
    });

    test('nothing, almost nothing or less reads as under 0.1 seconds', () {
      expect(plainSeconds(0), 'under 0.1 seconds');
      expect(plainSeconds(40), 'under 0.1 seconds');
      expect(plainSeconds(-120), 'under 0.1 seconds');
      expect(plainSeconds(50), 'about 0.1 seconds');
    });

    test('a time that is not a number reads as not known', () {
      expect(plainSeconds(double.nan), 'not known');
      expect(plainSeconds(double.infinity), 'not known');
    });

    test('never mentions milliseconds', () {
      for (var ms = 0; ms < 20000; ms += 37) {
        expect(plainSeconds(ms), isNot(contains('ms')), reason: '$ms');
        expect(plainSeconds(ms), contains('second'), reason: '$ms');
      }
    });

    test('can start a sentence', () {
      expect(plainSeconds(196, sentenceStart: true), 'About 0.2 seconds');
      expect(plainSeconds(0, sentenceStart: true), 'Under 0.1 seconds');
    });
  });
}
