import 'package:flutter_test/flutter_test.dart';
import 'package:pristine_andaman_driver/Model/my_ride_model.dart';
import 'package:pristine_andaman_driver/utils/open_rides.dart';

MyRideModel ride(String id, String day, String time, [String state = '1']) =>
    MyRideModel(
        bookingId: id, pickupDate: day, pickupTime: time, acceptReject: state);

void main() {
  final now = DateTime(2026, 12, 30, 12);

  test('the pickup time is read in all stored forms', () {
    final at = DateTime(2026, 12, 30, 13, 5);
    for (final time in ['01:05 PM', '1:05 pm', '13:05', '13:05:00']) {
      expect(pickupMoment(ride('1', '2026-12-30', time)), at, reason: time);
    }
    expect(pickupMoment(ride('1', '2026-12-30', '12:00 AM'))!.hour, 0);
    expect(pickupMoment(ride('1', '2026-12-30', 'null')), null);
    expect(pickupMoment(ride('1', 'null', '10:00')), null);
  });

  test('only a near or started ride opens itself', () {
    expect(rideOpensItself(ride('1', '2027-02-13', '10:15 AM'), now), false);
    expect(rideOpensItself(ride('1', '2026-12-30', '02:01 PM'), now), false);
    expect(rideOpensItself(ride('1', '2026-12-30', '02:00 PM'), now), true);
    expect(rideOpensItself(ride('1', '2026-12-30', '11:00 AM'), now), true);
    expect(rideOpensItself(ride('1', '2027-02-13', '10:15 AM', '6'), now), true);
    // without a readable time the ride must not be missed
    expect(rideOpensItself(ride('1', 'null', 'null'), now), true);
  });

  test('the started ride comes first, then the earliest pickup', () {
    final sorted = sortOpenRides([
      ride('far', '2027-02-13', '10:15 AM'),
      ride('soon', '2026-12-31', '10:15 AM'),
      ride('running', '2027-03-01', '10:15 AM', '6'),
    ]);
    expect([for (final r in sorted) r.bookingId], ['running', 'soon', 'far']);
  });
}
