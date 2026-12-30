// Driver wallet top-up, run against a LOCAL test server and a fake Razorpay.
// No real payment, no real key. Skipped unless both addresses are given:
//   flutter test test/wallet_topup_test.dart
//     --dart-define=SERVER_ROOT=http://127.0.0.1:8012/
//     --dart-define=FAKE_RAZORPAY=http://127.0.0.1:8099
//     --dart-define=TEST_DRIVER_ID=<test driver in the test database>
//     --dart-define=TEST_DRIVER_TOKEN=<login token of that driver>
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pristine_andaman_driver/DrawerPages/Wallet/add_money_page.dart';
import 'package:pristine_andaman_driver/DrawerPages/Wallet/wallet_page.dart';
import 'package:pristine_andaman_driver/utils/Demo_Localization.dart';
import 'package:pristine_andaman_driver/utils/constant.dart';
import 'package:shared_preferences/shared_preferences.dart';

const server = String.fromEnvironment('SERVER_ROOT');
const fakeRazorpay = String.fromEnvironment('FAKE_RAZORPAY');
const driverId = String.fromEnvironment('TEST_DRIVER_ID');
const driverToken = String.fromEnvironment('TEST_DRIVER_TOKEN');

/// Cuts the app off from the server.
bool offline = false;

class _TestHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    if (offline) throw const SocketException('offline (test)');
    return _TokenHttp(super.createHttpClient(context));
  }
}

/// Adds the login token. The app does this in AuthClient, but the live test
/// binding does not run the pages inside runWithClient.
class _TokenHttp implements HttpClient {
  _TokenHttp(this._inner);
  final HttpClient _inner;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final request = await _inner.openUrl(method, url);
    if (url.toString().startsWith(server)) {
      request.headers.set('Authorization', 'Bearer $driverToken');
    }
    return request;
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Map<String, dynamic>> call(String url, [Object? body]) async {
  final client = HttpClient();
  final request = body == null
      ? await client.openUrl('GET', Uri.parse(url))
      : await client.openUrl('POST', Uri.parse(url));
  if (body != null) {
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(body));
  }
  final response = await request.close();
  final text = await response.transform(utf8.decoder).join();
  client.close(force: true);
  return Map<String, dynamic>.from(jsonDecode(text));
}

Future<double> balance() async {
  final reply =
      await call('${server}api/driver/WalletV2/balance?driver_id=$driverId');
  return double.parse('${reply['data']['balance']}');
}

void main() {
  final binding = LiveTestWidgetsFlutterBinding.ensureInitialized()
      as LiveTestWidgetsFlutterBinding;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  HttpOverrides.global = _TestHttp();
  final bool ready = server.startsWith('http://127.0.0.1') &&
      fakeRazorpay.startsWith('http://127.0.0.1') &&
      driverId.isNotEmpty &&
      driverToken.isNotEmpty;

  final messenger = binding.defaultBinaryMessenger;
  final List<Map> opened = [];
  var paymentCount = 0;
  // What the driver does on the Razorpay page.
  String onPage = 'pay';

  setUp(() async {
    offline = false;
    opened.clear();
    curUserId = driverId;
    SharedPreferences.setMockInitialValues({'userId': driverId});
    await call('$fakeRazorpay/_control', {'mode': 'ok'});
    messenger.setMockMethodCallHandler(
        const MethodChannel('PonnamKarthik/fluttertoast'), (_) async => true);
    messenger.setMockMethodCallHandler(const MethodChannel('razorpay_flutter'),
        (request) async {
      if (request.method != 'open') return null;
      final options = Map.of(request.arguments as Map);
      opened.add(options);
      if (onPage == 'close' || onPage == 'fail') {
        return {
          'type': 1,
          'data': {'code': onPage == 'close' ? 2 : 0, 'message': onPage}
        };
      }
      final id =
          'pay_drv${DateTime.now().millisecondsSinceEpoch}${paymentCount++}';
      await call('$fakeRazorpay/_control', {
        'pay': {
          'id': id,
          'order_id': options['order_id'],
          'amount': options['amount'],
          'status': 'captured'
        }
      });
      final signed = await call('$fakeRazorpay/_sign',
          {'id': id, 'order_id': options['order_id']});
      if (onPage == 'pay_then_offline') offline = true;
      if (onPage == 'pay_then_razorpay_down') {
        await call('$fakeRazorpay/_control', {'mode': 'down'});
      }
      return {
        'type': 0,
        'data': {
          'razorpay_payment_id': id,
          'razorpay_order_id': options['order_id'],
          'razorpay_signature':
              onPage == 'wrong_signature' ? 'x' * 64 : signed['signature'],
        }
      };
    });
  });

  /// Text of the messages on the screen; page texts are not included.
  String snack() => find
      .descendant(of: find.byType(SnackBar), matching: find.byType(Text))
      .evaluate()
      .map((e) => (e.widget as Text).data ?? '')
      .join(' ');

  Future<void> wait(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue, reason: 'nothing happened; message: ${snack()}');
  }

  final pages = <String, Widget Function()>{
    'Wallet page': () => WalletPage(),
    'Add money page': () => AddMoneyPage(),
  };

  for (final page in pages.entries) {
    group(page.key, () {
      late Finder button;

      Future<void> tapPay(WidgetTester tester) async {
        await tester.ensureVisible(button);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(button);
        await tester.pump(const Duration(milliseconds: 100));
      }

      bool idle() =>
          find.byType(CircularProgressIndicator).evaluate().isEmpty;

      Future<void> payAmount(WidgetTester tester, String amount) async {
        // The page is opened over another one, as in the app.
        await tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          locale: const Locale('en', 'US'),
          supportedLocales: const [Locale('en', 'US')],
          localizationsDelegates: const [
            DemoLocalization.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => page.value())),
                child: const Text('open'),
              ),
            ),
          ),
        ));
        await wait(tester, () => find.text('open').evaluate().isNotEmpty);
        await tester.tap(find.text('open'));
        await tester.pump(const Duration(seconds: 1));
        await wait(
            tester,
            () =>
                find.byType(TextField).evaluate().isNotEmpty && idle());
        button = find
            .byWidgetPredicate((w) => w is ElevatedButton)
            .first;
        await tester.enterText(find.byType(TextField).first, amount);
        await tapPay(tester);
      }

      testWidgets('paid: the exact amount is added once', (tester) async {
        onPage = 'pay';
        final before = await balance();
        await payAmount(tester, '150');
        await wait(tester, () => opened.isNotEmpty);
        await tester.pump(const Duration(seconds: 3));
        expect(await balance(), before + 150);
        expect(opened.single['order_id'], startsWith('order_'));
        expect(opened.single['amount'], 15000);
        expect(opened.single['key'], startsWith('rzp_test_'));
      });

      for (final what in ['close', 'fail', 'wrong_signature']) {
        testWidgets('$what: no wallet money', (tester) async {
          onPage = what;
          final before = await balance();
          await payAmount(tester, '150');
          await wait(tester, () => opened.isNotEmpty);
          await tester.pump(const Duration(seconds: 2));
          expect(await balance(), before);
          // The driver can start a new payment.
          onPage = 'pay';
          await tester.pump(const Duration(seconds: 4));
          await tapPay(tester);
          await wait(tester, () => opened.length == 2);
          await tester.pump(const Duration(seconds: 2));
          expect(opened.last['order_id'], isNot(opened.first['order_id']));
          expect(await balance(), before + 150);
        });
      }

      for (final what in ['pay_then_offline', 'pay_then_razorpay_down']) {
        testWidgets('$what: retry adds the money without a second payment',
            (tester) async {
          onPage = what;
          final before = await balance();
          await payAmount(tester, '150');
          await wait(tester, () => opened.isNotEmpty);
          await tester.pump(const Duration(seconds: 2));
          offline = false;
          expect(await balance(), before);
          await call('$fakeRazorpay/_control', {'mode': 'ok'});
          await tester.pump(const Duration(seconds: 4));
          await tapPay(tester);
          await tester.pump(const Duration(seconds: 3));
          expect(opened, hasLength(1));
          expect(await balance(), before + 150);
        });
      }
    }, skip: ready ? false : 'needs the local test server');
  }
}
