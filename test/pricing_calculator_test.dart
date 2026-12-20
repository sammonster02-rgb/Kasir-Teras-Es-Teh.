import 'package:flutter_test/flutter_test.dart';

int lineTotal(int price, int qty) => price * qty;

void main() {
  test('menghitung total item berdasarkan harga dan jumlah', () {
    expect(lineTotal(7000, 3), 21000);
  });
}
