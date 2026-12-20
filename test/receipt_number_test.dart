import 'package:flutter_test/flutter_test.dart';

String receiptNumber(DateTime date, int sequence) =>
    'ETT-${date.year.toString().padLeft(4,'0')}${date.month.toString().padLeft(2,'0')}${date.day.toString().padLeft(2,'0')}-${sequence.toString().padLeft(4,'0')}';

void main() {
  test('nomor struk memakai tanggal dan urutan empat digit', () {
    expect(receiptNumber(DateTime(2026, 12, 19), 3), 'ETT-20261219-0003');
  });
}
