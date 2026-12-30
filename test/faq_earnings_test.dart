import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pristine_andaman_driver/DrawerPages/Profile/earnings.dart';
import 'package:pristine_andaman_driver/DrawerPages/faq_page.dart';
import 'package:pristine_andaman_driver/Model/earninghistoryModel.dart';

void main() {
  test('an answer without HTML stays exactly as it was typed', () {
    const typed = 'Call "Support"\nMon-Sat, 5 < 6 & it\'s FREE';
    expect((faqAnswer(' $typed ') as Text).data, typed);
  });

  test('an answer with HTML is not shown with its tags', () {
    expect(faqAnswer('<p>Hello</p>'), isA<Html>());
    expect(faqAnswer('Tom &amp; Co'), isA<Html>());
  });

  test('the report is a valid table', () {
    final lines = earningsCsv([
      {
        'uneaque_id': '7',
        'created_date': '2026-12-01',
        'customer_names': 'A "B"',
        'pickup_address': 'Road 1,\nIndore',
        'drop_address': '=HYPERLINK("x")',
        'amount': '100',
        'commission': 10,
        'commission_gst': -1.8,
        'net_amount': 88.2,
        'deductions_estimated': true,
      }
    ]).split('\r\n');
    expect(lines, hasLength(2));
    expect(
        lines[1],
        '"7","2026-12-01","A ""B""","Road 1, Indore","\'=HYPERLINK(""x"")",'
        '"100","10","-1.8","88.2","Deductions estimated"');
  });

  test('rides from an older server have no deductions', () {
    final old = EarninghistoryData.fromJson({'trip_id': '1'});
    expect(old.netAmount, isNull);
    expect(old.estimated, isFalse);
    final ride = EarninghistoryData.fromJson({
      'trip_id': '1',
      'commission': 10,
      'commission_gst': 1.8,
      'net_amount': 88.2,
      'deductions_estimated': true,
    });
    expect([ride.commission, ride.commissionGst, ride.netAmount],
        [10, 1.8, 88.2]);
    expect(ride.estimated, isTrue);
  });
}
