import 'package:dicho/admin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Audit timestamps preserve their timezone and accept legacy UTC', () {
    final expected = DateTime.utc(2026, 12, 13, 10).millisecondsSinceEpoch;
    for (final text in [
      '2026-12-13T10:00:00Z',
      '2026-12-13 10:00:00+00',
      '2026-12-13T17:00:00+07:00',
      '2026-12-13 10:00:00',
    ]) {
      expect(
        parseAuditTime(text)?.millisecondsSinceEpoch,
        expected,
        reason: text,
      );
    }
    expect(parseAuditTime('invalid'), isNull);
  });
}
