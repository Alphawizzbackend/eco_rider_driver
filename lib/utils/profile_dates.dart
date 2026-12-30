import 'package:intl/intl.dart';

const String _shown = 'dd-MM-yyyy';
const String _api = 'yyyy-MM-dd';

/// The server's format comes first. Parsing must be strict: otherwise
/// "2037-06-17" is accepted as day 2037 of June in the year 17.
const List<String> _formats = [
  _api,
  _shown,
  'yyyy-MM-dd HH:mm:ss',
  'dd-MM-yy',
  'dd/MM/yyyy',
  'dd/MM/yy',
  'yyyy/MM/dd',
  'dd MMM yyyy',
];

/// Birth or licence-expiry date as shown in the profile form. Empty when the
/// date is missing or not possible, so that the form asks for it.
String profileDateForDisplay(String? value) => _convert(value, _shown);

/// The same date as the server expects it.
String profileDateForApi(String? value) => _convert(value, _api);

String _convert(String? value, String format) {
  final date = _parse(value?.trim() ?? '');
  return date == null ? '' : DateFormat(format).format(date);
}

DateTime? _parse(String value) {
  for (final format in _formats) {
    try {
      final date = DateFormat(format).parseStrict(value);
      if (date.year >= 1900 && date.year <= 2100) return date;
    } on FormatException {
      // Try the next format.
    }
  }
  return null;
}
