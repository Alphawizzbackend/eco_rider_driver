import 'package:flutter_test/flutter_test.dart';
import 'package:pristine_andaman_driver/utils/profile_dates.dart';

void main() {
  test('server dates are shown day first', () {
    expect(profileDateForDisplay('2037-06-17'), '17-06-2037');
    expect(profileDateForDisplay('1994-06-18'), '18-06-1994');
    expect(profileDateForDisplay('2037-06-17 00:00:00'), '17-06-2037');
  });

  test('shown and picked dates are sent year first', () {
    expect(profileDateForApi('17-06-2037'), '2037-06-17');
    expect(profileDateForApi('18-06-1994'), '1994-06-18');
  });

  test('other known formats are read', () {
    for (final value in ['18/06/1994', '18-06-94', '18/06/94', '18 Jun 1994']) {
      expect(profileDateForApi(value), '1994-06-18', reason: value);
    }
  });

  test('leap days are kept, impossible dates are not moved to another day', () {
    expect(profileDateForDisplay('2028-02-29'), '29-02-2028');
    expect(profileDateForDisplay('2027-02-29'), '');
    expect(profileDateForApi('31-02-2030'), '');
  });

  test('missing and damaged dates are empty, so the form asks for them', () {
    for (final value in [
      null, '', ' ', 'null', 'abc', '0000-00-00', '0034-06-18', '0037-06-17' //
    ]) {
      expect(profileDateForDisplay(value), '', reason: '$value');
      expect(profileDateForApi(value), '', reason: '$value');
    }
  });

  test('a licence is expired from the day after its last valid day', () {
    final now = DateTime(2026, 12, 31, 23, 59);
    expect(licenceExpired('2026-12-30', now), true);
    expect(licenceExpired('2026-12-31', now), false);
    expect(licenceExpired('2035-01-01', now), false);
  });

  test('without a usable licence date nothing is called expired', () {
    for (final value in [
      null, '', 'null', 'abc', '0000-00-00', '0007-05-10', '1900-01-01' //
    ]) {
      expect(licenceExpired(value, DateTime(2026, 12, 31)), false,
          reason: '$value');
    }
  });

  test('saving again and again never changes a date', () {
    for (var day = DateTime.utc(1940);
        day.year <= 2060;
        day = day.add(const Duration(days: 1))) {
      final stored = day.toIso8601String().substring(0, 10);
      var value = stored;
      for (var save = 0; save < 2; save++) {
        value = profileDateForApi(profileDateForDisplay(value));
      }
      expect(value, stored);
    }
  });
}
