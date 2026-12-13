import 'package:flutter_test/flutter_test.dart';
import 'package:lectern/supporters.dart';

void main() {
  test('one name per line, skipping notes and blank lines', () {
    expect(parseSupporters('# note\nJoseph\n\n  Jane D.  \r\n# another\n'), ['Joseph', 'Jane D.']);
  });
  test('only notes means nobody yet', () {
    expect(parseSupporters('# just notes\n'), isEmpty);
  });
}
