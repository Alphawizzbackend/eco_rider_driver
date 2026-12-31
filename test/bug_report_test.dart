// @dart=3.0
// The driver app parts of the bug report of 30 December 2026: upcoming rides,
// the Back button, withdrawals and "Delete Account". Against a fake server, a
// fake map and fake phone services.
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:pristine_andaman_driver/Auth/Login/UI/LoginScreen.dart';
import 'package:pristine_andaman_driver/BookRide/complete_ride_dialog.dart';
import 'package:pristine_andaman_driver/DrawerPages/Home/offline_page.dart';
import 'package:pristine_andaman_driver/DrawerPages/Rides/my_rides_page.dart';
import 'package:pristine_andaman_driver/DrawerPages/Rides/ride_info_page.dart';
import 'package:pristine_andaman_driver/DrawerPages/Wallet/wallet_page.dart';
import 'package:pristine_andaman_driver/DrawerPages/app_drawer.dart';
import 'package:pristine_andaman_driver/Model/my_ride_model.dart';
import 'package:pristine_andaman_driver/Theme/style.dart';
import 'package:pristine_andaman_driver/utils/Demo_Localization.dart';
import 'package:pristine_andaman_driver/utils/auth_session.dart';
import 'package:pristine_andaman_driver/utils/constant.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// Requests the app sent ("last part of the url: body"), and the answers.
final sent = <String>[];
final answers = <String, Map>{};

http.Client fakeServer() => MockClient((request) async {
      final name = request.url.pathSegments.last;
      sent.add('$name: ${request.body}');
      return http.Response(
          jsonEncode(answers[name] ??
              {'status': false, 'message': 'no answer set', 'data': []}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });

class FakeMap extends GoogleMapsFlutterPlatform {
  @override
  Future<void> init(int mapId) async {}

  @override
  Widget buildViewWithConfiguration(
          int creationId, PlatformViewCreatedCallback onPlatformViewCreated,
          {required MapWidgetConfiguration widgetConfiguration,
          MapConfiguration mapConfiguration = const MapConfiguration(),
          MapObjects mapObjects = const MapObjects()}) =>
      const SizedBox.expand();
}

Map<String, dynamic> ride(String id, DateTime pickup, {String state = '1'}) => {
      'id': id,
      'booking_id': id,
      'uneaque_id': '88000$id',
      'pickup_date': DateFormat('yyyy-MM-dd').format(pickup),
      'pickup_time': DateFormat('hh:mm a').format(pickup),
      'drop_date': DateFormat('yyyy-MM-dd').format(pickup),
      'drop_time': '11:00 PM',
      'accept_reject': state,
      'status': 'Processing',
      'book_latitude': '22.71',
      'book_longitude': '75.85',
      'drop_latitude': '22.80',
      'drop_longitude': '75.90',
      'pickup_address': 'Palasia Square, Indore',
      'drop_address': 'Vijay Nagar, Indore',
      'username': 'Asha Test $id',
      'mobile': '9000000000',
      'trip_type': 'Local',
      'booking_type': 'Point to Point',
      'payment_media': 'Cash',
      'amount': '500',
    };

void setRides(List<Map> rides) => answers['get_driver_booking_ride'] =
    rides.isEmpty
        ? {'status': false, 'message': 'Not found'}
        : {'status': true, 'message': 'ok', 'data': rides};

void phoneTest(String name, Future<void> Function(WidgetTester t) body) =>
    testWidgets(
        name,
        (t) => http.runWithClient(() async {
              t.view.devicePixelRatio = 2;
              t.view.physicalSize = const Size(720, 1600);
              addTearDown(t.view.reset);
              await body(t);
              // Let messages and timers finish.
              await t.pumpWidget(const SizedBox());
              await t.pump(const Duration(seconds: 12));
            }, () => AuthClient(fakeServer())));

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> open(WidgetTester t, Widget page) async {
  await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: const [
              DemoLocalization.delegate,
              DefaultMaterialLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            home: page,
          )));
  await settle(t);
}

Future<void> tap(WidgetTester t, Finder what) async {
  await t.tap(what);
  await settle(t);
}

/// The Back button of the phone.
Future<void> back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  final now = DateTime.now();
  // A time with wide digits needs the most room on the ride page.
  final far = DateTime(now.year, now.month, now.day, 20, 8)
      .add(const Duration(days: 45));
  final soon = now.add(const Duration(minutes: 30));

  setUpAll(() async {
    await Firebase.initializeApp();
    GoogleMapsFlutterPlatform.instance = FakeMap();
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    // The font of the app; the letters of the test font are twice as wide.
    for (final family in ['Poppins', fontRegular, fontMedium, fontBold]) {
      final letters = FontLoader(family);
      for (final style in ['Regular', 'Medium', 'Bold']) {
        letters.addFont(rootBundle.load('assets/font/Poppins-$style.ttf'));
      }
      await letters.load();
    }
  });

  setUp(() {
    sent.clear();
    answers.clear();
    // A text file kept from the test before never arrives in the next one.
    rootBundle.clear();
    curUserId = '77';
    SharedPreferences.setMockInitialValues({'userId': '77'});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    void answer(String channel, Object? Function(MethodCall call) reply) =>
        messenger.setMockMethodCallHandler(
            MethodChannel(channel), (call) async => reply(call));
    answer('plugins.flutter.io/firebase_messaging', (call) {
      if (call.method.contains('requestPermission')) {
        return {
          for (final k in [
            'alert', 'announcement', 'authorizationStatus', 'badge', 'carPlay',
            'criticalAlert', 'lockScreen', 'notificationCenter',
            'showPreviews', 'timeSensitive', 'sound',
            'providesAppNotificationSettings'
          ])
            k: 1
        };
      }
      if (call.method.contains('getToken')) return {'token': 'fcm'};
      return null;
    });
    answer('dexterous.com/flutter/local_notifications', (_) => true);
    answer('PonnamKarthik/fluttertoast', (_) => true);
    answer('lyokone/location', (call) {
      if (call.method == 'getLocation') {
        return {'latitude': 22.71, 'longitude': 75.85, 'accuracy': 5.0};
      }
      return 1;
    });
    answer('razorpay_flutter', (_) => null);
    answer('plugins.it_nomads.com/flutter_secure_storage', (_) => null);
    answer('dev.fluttercommunity.plus/connectivity', (_) => 'wifi');
    answer('plugins.flutter.io/google_mobile_ads', (_) => null);
  });

  group('My Rides', () {
    phoneTest('accepted rides stand in "Upcoming", the next one first',
        (t) async {
      answers['get_all_complete'] = {'status': false, 'message': 'none'};
      setRides([ride('2', far), ride('1', soon)]);
      await open(t, MyRidesPage());
      expect(find.text('Upcoming'), findsOneWidget);
      await tap(t, find.text('Upcoming'));
      final ids = t
          .widgetList<Text>(find.textContaining('Trip ID - '))
          .map((w) => w.data);
      expect(ids, ['Trip ID - 880001', 'Trip ID - 880002']);
      expect(find.text('Accepted'), findsNWidgets(2));
      expect(find.text('Cancelled'), findsOneWidget); // only the tab
      expect(
          find.text(
              'Pickup - ${DateFormat('dd MMM, yyyy hh:mm a').format(far)}'),
          findsOneWidget);
    });
  });

  group('withdrawal', () {
    Future<void> enter(WidgetTester t, String amount) async {
      answers['balance'] = {
        'status': true,
        'data': {'balance': '1000'}
      };
      answers['minimum_balance'] = {
        'status': true,
        'data': [
          {'wallet_amount': '0'}
        ]
      };
      answers['send_windraw_request'] = {
        'status': true,
        'message': 'send Successfully'
      };
      bankName = 'State Bank';
      accountNumber = '123456789012';
      code = 'SBIN0001234';
      await open(t, WalletPage());
      await tap(t, find.text('Withdraw Money'));
      await t.enterText(find.byType(TextField).last, amount);
      await t.ensureVisible(find.widgetWithText(ElevatedButton, 'Submit'));
      await tap(t, find.widgetWithText(ElevatedButton, 'Submit'));
    }

    bool sentIt() => sent.any((r) => r.startsWith('send_windraw_request'));

    phoneTest('asks with the amount and the account before it is sent',
        (t) async {
      await enter(t, '100');
      final question = t
          .widget<Text>(find.descendant(
              of: find.byType(AlertDialog),
              matching: find.textContaining('will be sent to')))
          .data;
      expect(question, contains('₹100'));
      expect(question, contains('State Bank'));
      expect(question, contains('123456789012'));
      await tap(t, find.text('Cancel'));
      expect(sentIt(), false);
    });

    phoneTest('is sent once after a yes', (t) async {
      await enter(t, '100');
      await tap(t, find.text('Withdraw'));
      expect(sent.where((r) => r.startsWith('send_windraw_request')),
          ['send_windraw_request: driver_id=77&amount=100']);
    });

    phoneTest('the bank account cannot be changed on this page', (t) async {
      await enter(t, '');
      final fields = t.widgetList<TextField>(find.byType(TextField)).toList();
      expect([for (final f in fields) f.readOnly], [true, true, true, false]);
      expect(sentIt(), false);
    });
  });

  phoneTest('overtime of a prepaid ride: the driver is told to collect it',
      (t) async {
    final done = MyRideModel.fromJson(
        ride('5', now, state: '3')..['payment_media'] = 'Wallet');
    await open(t, Scaffold(body: CompleteRideDialog(done, collectInCash: 120)));
    expect(
        find.text(
            'Please collect ₹120 in cash from the customer for the overtime.'),
        findsOneWidget);
    await open(t, Scaffold(body: CompleteRideDialog(done)));
    expect(find.text('Ride Completed'), findsOneWidget);
    expect(find.textContaining('Please collect'), findsNothing);
  });

  group('delete account', () {
    Future<void> ask(WidgetTester t, Map answer) async {
      answers['delete_driver'] = answer;
      await open(t, Scaffold(body: AppDrawer(onResult: (_) {})));
      await t.pump(const Duration(seconds: 6)); // the message bar goes away
      await settle(t);
      await t.scrollUntilVisible(find.text('Delete Account'), 200,
          scrollable: find.byType(Scrollable).first);
      await tap(t, find.text('Delete Account'));
    }

    bool sentIt() => sent.any((r) => r.startsWith('delete_driver'));

    phoneTest('nothing happens without a yes', (t) async {
      await ask(t, {'status': true});
      expect(find.text('Delete account?'), findsOneWidget);
      await tap(t, find.text('Keep account'));
      expect(sentIt(), false);
    });

    phoneTest('a refusal is explained and the driver stays signed in',
        (t) async {
      const reason = 'You still have Rs 400 in your wallet.';
      await ask(t, {'status': false, 'message': reason});
      await tap(t, find.text('Delete'));
      expect(find.text(reason), findsOneWidget);
      await tap(t, find.text('OK'));
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(AppDrawer), findsOneWidget);
    });

    phoneTest('leads to the login page', (t) async {
      await ask(t, {'status': true, 'message': 'ok'});
      await tap(t, find.text('Delete'));
      expect(sent.last, isNot(isEmpty));
      expect(sentIt(), true);
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });

  group('home page and ride page', () {
    phoneTest('a ride for a later day does not lock the driver', (t) async {
      setRides([ride('2', far)]);
      await open(t, OfflinePage(''));
      expect(find.byType(RideInfoPage), findsNothing);
      expect(find.byIcon(Icons.menu), findsOneWidget);
      expect(find.text('Upcoming ride'), findsOneWidget);
      // The driver can look at it and come back.
      await tap(t, find.text('Upcoming ride'));
      expect(find.byType(RideInfoPage), findsOneWidget);
      expect(find.text('Pickup'), findsOneWidget);
      expect(find.text('Booked on'), findsNothing);
      await tap(t, find.byTooltip('Back'));
      expect(find.byType(RideInfoPage), findsNothing);
      expect(find.text('Upcoming ride'), findsOneWidget);
    });

    phoneTest('a near ride opens itself once, Back leads home', (t) async {
      setRides([ride('2', far), ride('1', soon)]);
      await open(t, OfflinePage(''));
      expect(find.byType(RideInfoPage), findsOneWidget);
      expect(find.text('Asha Test 1'), findsOneWidget);
      await back(t);
      expect(find.byType(RideInfoPage), findsNothing);
      await settle(t);
      expect(find.byType(RideInfoPage), findsNothing);
      expect(find.text('Upcoming ride'), findsOneWidget);
    });

    phoneTest('a started ride stays open', (t) async {
      setRides([ride('3', far, state: '6')]);
      await open(t, OfflinePage(''));
      expect(find.byType(RideInfoPage), findsOneWidget);
      expect(find.byTooltip('Back'), findsNothing);
      await back(t);
      expect(find.byType(RideInfoPage), findsOneWidget);
    });

    phoneTest('without a ride there is no card', (t) async {
      setRides([]);
      await open(t, OfflinePage(''));
      expect(find.byIcon(Icons.menu), findsOneWidget);
      expect(find.byType(RideInfoPage), findsNothing);
      expect(find.text('Upcoming ride'), findsNothing);
    });
  });

  group('driving licence', () {
    String day(DateTime date, String format) => DateFormat(format).format(date);

    Future<void> home(WidgetTester t, DateTime? expiry,
        {String verified = '1'}) async {
      await t.pumpWidget(const SizedBox()); // A second visit loads the profile again.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('dev.fluttercommunity.plus/device_info'),
              (_) async => {
                    for (final k in [
                      'board', 'bootloader', 'brand', 'device', 'display',
                      'fingerprint', 'hardware', 'host', 'id', 'manufacturer',
                      'model', 'product', 'tags', 'type', 'serialNumber' //
                    ])
                      k: 'test',
                    'isPhysicalDevice': true,
                    'version': {
                      'codename': 'REL', 'incremental': '1', 'previewSdkInt': 0,
                      'release': '14', 'sdkInt': 34 //
                    },
                    'displayMetrics': {
                      'widthPx': 720.0, 'heightPx': 1600.0,
                      'xDpi': 320.0, 'yDpi': 320.0 //
                    },
                  });
      setRides([]);
      answers['get_profile_driver'] = {
        'status': true,
        'message': 'ok',
        'image_path': '',
        'data': {
          'user_name': 'Test Driver',
          'email': 'driver@example.com',
          'phone': '9000000001',
          'gender': 'Male',
          'driving_exp': '5',
          'dob': '1990-05-01',
          'driver_console_alcohal': 'no',
          'license_no': 'MP0920110012345',
          'driving_expire': expiry == null ? null : day(expiry, 'yyyy-MM-dd'),
          'address': '12 Test Road, Indore',
          'region': 'Vijay Nagar',
          'state': 'Madhya Pradesh',
          'city': 'Indore',
          'pin_code': '452010',
          'bank_name': 'State Bank of India',
          'account_number': '123456789',
          'ifsc_code': 'SBIN0001234',
          'is_active': '1',
          'is_verified': verified,
        },
      };
      await open(t, OfflinePage(''));
    }

    final notice = find.text('Your driving licence has expired');

    phoneTest('a valid licence and a missing date show no notice', (t) async {
      await home(t, now);
      expect(sent.any((s) => s.startsWith('get_profile_driver')), true);
      expect(notice, findsNothing);
      await home(t, null);
      expect(notice, findsNothing);
    });

    phoneTest('a renewed one waits for the check of the office', (t) async {
      final next = now.add(const Duration(days: 900));
      await home(t, next, verified: '2');
      expect(notice, findsNothing);
      expect(
          find.text('Your new driving licence is being checked'), findsOneWidget);
      await home(t, next, verified: '0');
      expect(
          find.text('Your new driving licence is being checked'), findsNothing);
    });

    phoneTest('an expired one is explained and can be renewed', (t) async {
      final old = now.subtract(const Duration(days: 1));
      await home(t, old);
      await tap(t, notice);
      final field = find.text(day(old, 'dd-MM-yyyy'));
      await t.ensureVisible(field);
      await settle(t);
      // The calendar starts with the year, so that nobody picks a near day.
      await tap(t, field);
      expect(find.byType(YearPicker), findsOneWidget);
      await tap(t, find.text('${now.year + 6}'));
      await tap(t, find.text('OK'));
      expect(field, findsNothing);
      expect(find.textContaining('-${now.year + 6}'), findsOneWidget);
      // The server wants a photo of the new licence: the form stays open.
      const wanted = 'Please add a photo of the front of your new licence.';
      answers['api_driverupdateprofile'] = {'status': false, 'message': wanted};
      await tap(t, find.widgetWithText(ElevatedButton, 'Update Profile'));
      expect(sent.last, contains('"driving_expire"\r\n\r\n${now.year + 6}-'));
      expect(find.text(wanted), findsOneWidget);
      expect(find.textContaining('-${now.year + 6}'), findsOneWidget);
    });
  });
}
