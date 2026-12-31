// Which of the accepted rides opens by itself, and which one waits in the list
// "Upcoming" of My Rides.
import 'package:intl/intl.dart';
import 'package:pristine_andaman_driver/Model/my_ride_model.dart';

/// An accepted ride opens by itself from this long before its pickup time.
const Duration rideOpensBefore = Duration(hours: 2);

/// Reads "2027-02-13" with "10:15 AM", "10:15" or "10:15:00".
DateTime? pickupMoment(MyRideModel ride) {
  final day = DateTime.tryParse((ride.pickupDate ?? '').toString().trim());
  final time = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*([ap]m)?$',
          caseSensitive: false)
      .firstMatch((ride.pickupTime ?? '').toString().trim());
  if (day == null || time == null) return null;
  int hour = int.parse(time.group(1)!);
  final half = time.group(3)?.toLowerCase();
  if (half == 'pm' && hour < 12) hour += 12;
  if (half == 'am' && hour == 12) hour = 0;
  return DateTime(
      day.year, day.month, day.day, hour, int.parse(time.group(2)!));
}

bool rideIsStarted(MyRideModel ride) => ride.acceptReject.toString() == '6';

bool rideOpensItself(MyRideModel ride, DateTime now) {
  if (rideIsStarted(ride)) return true;
  final pickup = pickupMoment(ride);
  // Without a readable time the driver must not miss the ride.
  return pickup == null || !pickup.isAfter(now.add(rideOpensBefore));
}

/// The started ride first, then by pickup time.
List<MyRideModel> sortOpenRides(List<MyRideModel> rides) {
  final far = DateTime(9999);
  return [...rides]..sort((a, b) {
      if (rideIsStarted(a) != rideIsStarted(b)) return rideIsStarted(a) ? -1 : 1;
      return (pickupMoment(a) ?? far).compareTo(pickupMoment(b) ?? far);
    });
}

String pickupText(MyRideModel ride) {
  final pickup = pickupMoment(ride);
  return pickup == null
      ? '${ride.pickupDate ?? ''} ${ride.pickupTime ?? ''}'.trim()
      : DateFormat('dd MMM, yyyy hh:mm a').format(pickup);
}
