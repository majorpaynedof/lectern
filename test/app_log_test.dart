// Tests for the log file's token blanking. Run with: flutter test
import 'package:flutter_test/flutter_test.dart';
import 'package:lectern/app_log.dart';

void main() {
  test('tokens in addresses are blanked', () {
    expect(AppLog.redact('GET http://abs/api/items/1/cover?token=abc.def&width=300'),
        'GET http://abs/api/items/1/cover?token=…&width=300');
  });
  test('Bearer headers are blanked', () {
    expect(AppLog.redact('Authorization: Bearer eyJhbGci.x.y'), 'Authorization: Bearer …');
  });
  test('other text is left alone', () {
    expect(AppLog.redact('Saved 175 s.'), 'Saved 175 s.');
  });
}
