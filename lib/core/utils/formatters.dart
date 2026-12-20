import 'package:intl/intl.dart';

String rupiah(num value) => NumberFormat.currency(
  locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0,
).format(value);

String dateTimeLabel(int millis) => DateFormat('dd/MM/yyyy HH:mm', 'id_ID')
    .format(DateTime.fromMillisecondsSinceEpoch(millis));
