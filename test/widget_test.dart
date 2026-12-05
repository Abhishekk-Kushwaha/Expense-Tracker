import 'package:flutter_test/flutter_test.dart';
import 'package:penny/utils/format.dart';

void main() {
  test('formats rupees in Indian grouping', () {
    expect(money(12345600), '₹1,23,456');
    expect(money(-25050), '−₹250.50');
    expect(money(10100, sign: true), '+₹101');
  });

  test('week starts on the right day', () {
    final fri = DateTime(2026, 12, 4);
    expect(startOfWeek(fri, monday: true), DateTime(2026, 11, 30));
    expect(startOfWeek(fri, monday: false), DateTime(2026, 11, 29));
  });
}
