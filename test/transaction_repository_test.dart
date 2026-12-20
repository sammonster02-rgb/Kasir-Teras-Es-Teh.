import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uang diterima tidak boleh kurang dari total untuk tunai', () {
    const total = 18000;
    const received = 20000;
    expect(received >= total, isTrue);
    expect(received - total, 2000);
  });
}
