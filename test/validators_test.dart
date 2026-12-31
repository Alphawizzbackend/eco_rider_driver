// The input rules of the forms.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pristine_andaman_driver/Auth/Registration/signup_phone_screen.dart';
import 'package:pristine_andaman_driver/utils/validators.dart';

/// Every value of the list passes or fails the check.
void allOk(String? Function(String?) check, List<String> values) {
  for (final v in values) {
    expect(check(v), isNull, reason: '"$v" should be accepted');
  }
}

void allBad(String? Function(String?) check, List<String?> values) {
  for (final v in values) {
    expect(check(v), isNotNull, reason: '"$v" should be refused');
  }
}

String typed(List<TextInputFormatter> rules, String text) {
  var value = TextEditingValue(text: text);
  for (final rule in rules) {
    value = rule.formatEditUpdate(TextEditingValue.empty, value);
  }
  return value.text;
}

void main() {
  test('mobile number', () {
    allOk(Validators.mobile, [
      '9876543210',
      '6000000000',
      ' 9876543210 ',
      '+91 98765 43210',
      '09876543210'
    ]);
    allBad(Validators.mobile, [
      null,
      '',
      'null',
      '12345',
      '5876543210',
      '98765432101',
      '98765abcde',
      '9876543210 1'
    ]);
    expect(Validators.mobileDigits('+91 98765-43210'), '9876543210');
    expect(Validators.mobileDigits('test@example.com'), '');
  });

  test('a pasted number keeps its 10 digits', () {
    expect(typed(Validators.mobileInput, '+91 98765 43210'), '9876543210');
    expect(typed(Validators.mobileInput, '098765 43210'), '9876543210');
    expect(typed(Validators.mobileInput, '9198765'), '9198765');
    expect(typed(Validators.mobileInput, '98a7'), '987');
    expect(typed(Validators.mobileInput, '98765432109999'), '9876543210');
  });

  test('name', () {
    allOk(Validators.name, [
      'Om',
      'Ravi Kumar',
      "D'Souza",
      'A. P. J. Abdul Kalam',
      'Anne-Marie',
      'José'
    ]);
    allBad(Validators.name, [
      null,
      '',
      '   ',
      'null',
      'A',
      '12345',
      'Ravi1',
      '<b>Ravi</b>',
      '...',
      'रवि',
      'a' * 51
    ]);
  });

  test('email', () {
    allOk(Validators.email, [
      'a@b.in',
      'first.last+tag@mail.example.com',
      ' test@example.com ',
      'x@example.technology'
    ]);
    allBad(Validators.email, [
      null,
      '',
      'test',
      'test@',
      '@example.com',
      'a b@example.com',
      'a..b@example.com',
      '.a@example.com',
      'a.@example.com',
      'a@b',
      '<script>@example.com',
      '${'a' * 100}@example.com'
    ]);
    expect(Validators.email('${'a' * 45}@example.com', max: 50), isNotNull);
  });

  test('OTP', () {
    expect(Validators.otp('123456', 6), isNull);
    expect(Validators.otp('0000', 4), isNull);
    for (final v in [null, '', '12345', '1234567', '12a456', '12 456']) {
      expect(Validators.otp(v, 6), isNotNull);
    }
    expect(typed(Validators.digits(4), '1a2b3c4d5'), '1234');
  });

  test('referral code is optional', () {
    allOk(Validators.referralCode, ['', 'ECO123', 'ab_c-9']);
    allBad(Validators.referralCode, ['ABC DEF', "x' OR 1", 'A' * 12]);
  });

  test('an old value that was not changed stays allowed', () {
    expect(Validators.ifChanged('R4vi', 'R4vi', Validators.name), isNull);
    expect(Validators.ifChanged(' R4vi ', 'R4vi', Validators.name), isNull);
    expect(Validators.ifChanged('R5vi', 'R4vi', Validators.name), isNotNull);
    expect(Validators.ifChanged('', '', Validators.name), isNotNull);
    expect(Validators.ifChanged('null', 'null', Validators.name), isNotNull);
  });

  test('licence', () {
    allOk(Validators.licence,
        ['MH12 20110012345', 'mh-12-20110012345', 'DL/1420110012345']);
    allBad(Validators.licence,
        [null, '', 'ABC', 'ABCDEFGHIJ', 'MH12<script>', 'MH12' * 6]);
    final now = DateTime.now();
    expect(Validators.licenceExpiry(null), isNotNull);
    expect(Validators.licenceExpiry(now), isNull);
    expect(
        Validators.licenceExpiry(now.add(const Duration(days: 400))), isNull);
    expect(Validators.licenceExpiry(now.subtract(const Duration(days: 1))),
        isNotNull);
  });

  test('experience', () {
    allOk(Validators.experience, ['0', '5', '60']);
    allBad(Validators.experience, [null, '', '61', '-1', '2.5', 'five']);
  });

  test('address', () {
    allOk(Validators.address,
        ['12/4, MG Road', 'Flat #5, "Shanti" Apts. (2nd floor)']);
    allBad(Validators.address,
        [null, '', 'ab', '12345', '<img src=x>', 'a' * 301]);
    final region = (String? v) => Validators.place(v, 'region', digits: true);
    final city = (String? v) => Validators.place(v, 'city');
    allOk(region, ['Sector 21', 'North Goa']);
    allOk(city, ['Pune', 'Diu', 'Dadra & Nagar Haveli', 'Bangalore (Urban)']);
    allBad(city, [null, '', 'P', 'Pune 1', '12345', '<b>Pune</b>', 'a' * 61]);
    allOk(Validators.pinCode, ['411001']);
    allBad(
        Validators.pinCode, [null, '', '011001', '41100', '4110011', '41100a']);
  });

  test('bank', () {
    allOk(Validators.accountNumber,
        ['123456789', '001234567890', '123456789012345678']);
    allBad(Validators.accountNumber, [
      null,
      '',
      '12345678',
      '1234567890123456789',
      '000000000',
      '-123456789',
      '12345 6789'
    ]);
    allOk(Validators.ifsc, ['SBIN0001234', 'hdfc0abc123']);
    allBad(Validators.ifsc,
        [null, '', 'SBIN1001234', 'SBI00001234', 'SBIN000123']);
    allOk(Validators.upi, ['', 'name@okaxis', '9876543210@paytm']);
    allBad(Validators.upi, ['name', 'a@okaxis', 'name@', 'na me@okaxis']);
  });

  test('emergency contacts', () {
    expect(Validators.emergencyMobile(''), isNull);
    expect(Validators.emergencyMobile('9876543210', own: '9000000000'), isNull);
    expect(
        Validators.emergencyMobile('9876543210', own: '9876543210'), isNotNull);
    expect(Validators.emergencyMobile('9876543210', other: '9876543210'),
        isNotNull);
    expect(Validators.emergencyMobile('12345'), isNotNull);
    allOk(Validators.emergencyEmail, ['', 'a@b.in']);
    allBad(Validators.emergencyEmail, ['a@b']);
  });

  test('amount', () {
    String? check(String? v) => Validators.amount(v, max: 50000);
    allOk(check, ['1', '50000']);
    allBad(check,
        [null, '', '0', '-5', '50001', '1.5', '1e3', 'abc', '9999999999']);
    expect(Validators.amount('100', max: 99.5, tooMuch: 'Only 99'), 'Only 99');
  });

  testWidgets('signup: a pasted number works, a wrong one shows an error',
      (t) async {
    await t.pumpWidget(const MaterialApp(home: SignupPhoneScreen()));
    final field = find.byType(TextFormField);
    await t.enterText(field, '1234567890');
    (t.state(find.byType(Form)) as FormState).validate();
    await t.pump();
    expect(find.text('Please enter a valid 10 digit mobile number'),
        findsOneWidget);
    await t.enterText(field, '+91 98765 43210');
    expect(find.text('9876543210'), findsOneWidget);
    expect((t.state(find.byType(Form)) as FormState).validate(), isTrue);
  });
}
