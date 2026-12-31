// @dart=3.0
// Login, forgot password, signup and session handling, against a fake server.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pristine_andaman_driver/Auth/ForgotPassword/forgot_password_screen.dart';
import 'package:pristine_andaman_driver/Auth/Login/UI/LoginScreen.dart';
import 'package:pristine_andaman_driver/Auth/Registration/signUp.dart';
import 'package:pristine_andaman_driver/Auth/Registration/signup_otp_screen.dart';
import 'package:pristine_andaman_driver/Auth/Registration/signup_phone_screen.dart';
import 'package:pristine_andaman_driver/Auth/Verification/UI/verification_page.dart';
import 'package:pristine_andaman_driver/Auth/auth_widgets.dart';
import 'package:pristine_andaman_driver/utils/auth_session.dart';
import 'package:pristine_andaman_driver/utils/test_otp.dart';
import 'package:pristine_andaman_driver/utils/common.dart';
import 'package:pristine_andaman_driver/utils/constant.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// Requests the app sent, and the answer for each endpoint (last url part).
final sent = <http.Request>[];
final answers = <String, (int, Map)>{};
final ended = <String>[];

http.Client fakeServer() => MockClient((request) async {
      sent.add(request);
      await Future.delayed(const Duration(milliseconds: 50));
      final (code, body) = answers[request.url.pathSegments.last] ??
          (200, {'status': false, 'message': 'no answer set'});
      return http.Response(jsonEncode(body), code);
    });

const loginOk = {
  'status': true,
  'message': 'Login Successfully',
  'data': {'id': '77'},
  'token': 'tok-77',
  'account_state': 'active',
};

void loginTest(String name, Future<void> Function(WidgetTester t) body) =>
    testWidgets(
        name,
        (t) => http.runWithClient(() async {
              t.view.devicePixelRatio = 2;
              t.view.physicalSize = const Size(780, 1700);
              addTearDown(t.view.reset);
              await body(t);
              // Let messages and countdown timers finish.
              await t.pumpWidget(const SizedBox());
              await t.pump(const Duration(seconds: 5));
            }, () => AuthClient(fakeServer())));

Future<void> open(WidgetTester t, Widget page) async {
  await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MaterialApp(
          initialRoute: 'start',
          routes: {
            'start': (_) => page,
            '/': (_) => const Scaffold(body: Text('HOME PAGE')),
          })));
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder button(String title) => find.widgetWithText(AuthButton, title);

Future<void> openEmailLogin(WidgetTester t) async {
  await open(t, const LoginScreen());
  await t.tap(find.text('Email & Password'));
  await settle(t);
}

void main() {
  setUp(() async {
    sent.clear();
    answers.clear();
    ended.clear();
    curUserId = null;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await AuthSession.clear();
    AuthSession.onEnded = ended.add;
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('dev.fluttercommunity.plus/connectivity'),
            (_) async => 'wifi');
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('dev.fluttercommunity.plus/device_info'),
            (_) async => throw PlatformException(code: 'test'));
  });

  loginTest('email login: checks the input before it calls the server',
      (t) async {
    await openEmailLogin(t);
    await t.tap(button('Login'));
    await settle(t);
    expect(find.text('Please Enter Email'), findsOneWidget);
    expect(find.text('Please Enter Password'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'abc');
    await t.tap(button('Login'));
    await settle(t);
    expect(find.text('Please enter valid email (example@gmail.com)'),
        findsOneWidget);
    expect(sent, isEmpty);
  });

  loginTest('password can be shown and hidden', (t) async {
    await openEmailLogin(t);
    bool hidden() => t
        .widget<EditableText>(find.descendant(
            of: find.byType(PasswordField), matching: find.byType(EditableText)))
        .obscureText;
    expect(hidden(), isTrue);
    await t.tap(find.byTooltip('Show password'));
    await t.pump();
    expect(hidden(), isFalse);
    await t.tap(find.byTooltip('Hide password'));
    await t.pump();
    expect(hidden(), isTrue);
  });

  loginTest('email login: loading, wrong password, then success', (t) async {
    await openEmailLogin(t);
    await t.enterText(find.byType(TextFormField).first, ' a@test.com ');
    await t.enterText(find.byType(TextFormField).last, 'wrong');
    answers['login_driver'] =
        (200, {'status': false, 'message': 'Email or password is wrong'});
    await t.tap(button('Login'));
    await t.pump(const Duration(milliseconds: 20));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await settle(t);
    expect(find.text('Email or password is wrong'), findsOneWidget);
    expect(AuthSession.token, isNull);

    await t.enterText(find.byType(TextFormField).last, 'Right pass1 ');
    answers['login_driver'] = (200, loginOk);
    await t.tap(button('Login'));
    await settle(t);
    expect(sent.last.bodyFields['user_email'], 'a@test.com');
    expect(sent.last.bodyFields['password'], 'Right pass1 ');
    expect(find.text('HOME PAGE'), findsOneWidget);
    expect(AuthSession.token, 'tok-77');
    expect(curUserId, '77');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('userId'), '77');
    expect(prefs.getKeys().any((k) => '${prefs.get(k)}'.contains('tok-77')),
        isFalse,
        reason: 'the token belongs in the secure storage only');
    await AuthSession.load();
    expect(AuthSession.token, 'tok-77');
  });

  loginTest('a driver who is not approved is not logged in', (t) async {
    await openEmailLogin(t);
    await t.enterText(find.byType(TextFormField).first, 'a@test.com');
    await t.enterText(find.byType(TextFormField).last, 'Right1234');
    answers['login_driver'] = (
      200,
      {'status': false, 'message': 'Wait', 'account_state': 'inactive'}
    );
    await t.tap(button('Login'));
    await settle(t);
    expect(find.text('Wait For Admin Approval'), findsOneWidget);
    expect(AuthSession.token, isNull);
  });

  loginTest('OTP login: only the server decides if the OTP is right',
      (t) async {
    await open(t, const LoginScreen());
    await t.enterText(find.byType(TextFormField), '9100000001');
    answers['send_otp_driver'] = (
      200,
      {'status': true, 'message': 'OTP sent', 'otp': '1111', 'resend_after': 60}
    );
    await t.tap(button('Send OTP'));
    await settle(t);
    expect(find.byType(VerificationPage), findsOneWidget);
    expect(find.textContaining('1111'), findsNothing);

    answers['verify_otp_driver'] =
        (200, {'status': false, 'message': 'Invalid OTP'});
    await t.enterText(find.byType(TextFormField), '123456');
    await t.pump();
    await t.tap(find.textContaining(RegExp('verify', caseSensitive: false)).last);
    await settle(t);
    expect(sent.last.bodyFields['otp'], '123456');
    expect(find.text('Invalid OTP'), findsOneWidget);
    expect(AuthSession.token, isNull);

    answers['verify_otp_driver'] = (200, loginOk);
    await t.enterText(find.byType(TextFormField), '654321');
    await t.pump();
    await t.tap(find.textContaining(RegExp('verify', caseSensitive: false)).last);
    await settle(t);
    expect(find.text('HOME PAGE'), findsOneWidget);
    expect(AuthSession.token, 'tok-77');
  });

  loginTest('test mode: the OTP pages show the code only if the server sends it',
      (t) async {
    (int, Map) sentWith(String? otp) => (
          200,
          {
            'status': true,
            'message': 'OTP sent',
            'resend_after': 60,
            if (otp != null) 'test_otp': otp,
          }
        );

    answers['send_otp_driver'] = sentWith('112233');
    await open(t, const LoginScreen());
    await t.enterText(find.byType(TextFormField), '9100000001');
    await t.tap(button('Send OTP'));
    await settle(t);
    expect(find.text('Test OTP: 112233'), findsOneWidget);

    answers['forgot_password_driver'] = sentWith('223344');
    await t.pumpWidget(const SizedBox());
    await open(t, const ForgotPasswordScreen(identifier: '9100000001'));
    await t.tap(button('Send OTP'));
    await settle(t);
    expect(find.text('Test OTP: 223344'), findsOneWidget);

    // The test font is much wider than the real one.
    t.view.physicalSize = const Size(1400, 1700);
    answers['api_driver_register_send_otp'] = sentWith('334455');
    await t.pumpWidget(const SizedBox());
    await open(t, const SignupPhoneScreen());
    await t.enterText(find.byType(TextFormField), '9100000001');
    await t.tap(find.textContaining(RegExp('otp', caseSensitive: false)).last);
    await settle(t);
    expect(find.byType(SignupOtpScreen), findsOneWidget);
    expect(find.text('Test OTP: 334455'), findsOneWidget);

    // A normal server sends no code; an older one must not stay either.
    answers['send_otp_driver'] = sentWith(null);
    await t.pumpWidget(const SizedBox());
    await open(t, const LoginScreen());
    await t.enterText(find.byType(TextFormField), '9100000001');
    await t.tap(button('Send OTP'));
    await settle(t);
    expect(find.byType(VerificationPage), findsOneWidget);
    expect(find.textContaining('Test OTP'), findsNothing);
  });

  loginTest('old server: its 4 digit OTP is shown and can be sent', (t) async {
    addTearDown(() => TestOtp.code.value = null);
    answers['send_otp_driver'] = (
      200,
      {'status': true, 'message': 'Otp Sent Succesfully', 'otp': 4321}
    );
    await open(t, const LoginScreen());
    await t.enterText(find.byType(TextFormField), '9100000001');
    await t.tap(button('Send OTP'));
    await settle(t);
    expect(find.text('Test OTP: 4321'), findsOneWidget);
    expect(find.textContaining('4-digit OTP'), findsOneWidget);

    answers['verify_otp_driver'] =
        (200, {'status': false, 'message': 'Invalid OTP'});
    await t.enterText(find.byType(TextFormField), '4321');
    await t.pump();
    await t.tap(find.textContaining(RegExp('verify', caseSensitive: false)).last);
    await settle(t);
    expect(sent.last.bodyFields['otp'], '4321');
  });

  loginTest('old server: email login uses its own address', (t) async {
    // The helper gives this message for an error page of the old server.
    answers['login_driver'] =
        (500, {'status': false, 'message': 'Something went wrong'});
    answers['api_driverlogin'] =
        (200, {'status': false, 'message': 'incorrect password'});
    await openEmailLogin(t);
    await t.enterText(find.byType(TextFormField).first, 'a@test.com');
    await t.enterText(find.byType(TextFormField).last, 'Secret123');
    await t.tap(button('Login'));
    await settle(t);
    expect(find.text('incorrect password'), findsOneWidget);
    expect(sent.last.url.toString(),
        endsWith('/api/Authentication/api_driverlogin'));
    expect(sent.last.bodyFields['user_email'], 'a@test.com');
    expect(sent.last.bodyFields['password'], 'Secret123');

    answers['api_driverlogin'] = (
      200,
      {
        'status': true,
        'message': 'User login successful.',
        'data': {'id': '77'}
      }
    );
    await t.tap(button('Login'));
    await settle(t);
    expect(find.text('HOME PAGE'), findsOneWidget);
  });

  loginTest('old server: forgot password shows the OTP and saves', (t) async {
    addTearDown(() => TestOtp.code.value = null);
    // The helper gives this message for an error page of the old server.
    answers['forgot_password_driver'] =
        (500, {'status': false, 'message': 'Something went wrong'});
    answers['send_otp_driver'] = (
      200,
      {'status': true, 'message': 'Otp Sent Succesfully', 'otp': 4321}
    );
    answers['verify_otp_driver'] =
        (200, {'status': true, 'message': 'Otp Verify Succesfully'});
    answers['api_driverforgotpassword'] =
        (200, {'status': true, 'message': 'User Password Updated Successfully.'});
    await open(t, const ForgotPasswordScreen());
    await t.enterText(find.byType(TextFormField), '9100000001');
    await t.tap(button('Send OTP'));
    await t.pump(const Duration(seconds: 9));
    await settle(t);
    expect(find.text('Test OTP: 4321'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '4321');
    await t.tap(button('Verify OTP'));
    await settle(t);
    expect(sent.last.bodyFields['otp'], '4321');
    await t.enterText(find.byType(TextFormField).first, 'NewPass123');
    await t.enterText(find.byType(TextFormField).last, 'NewPass123');
    await t.tap(button('Save Password'));
    await settle(t);
    expect(sent.last.url.toString(),
        endsWith('/api/Authentication/api_driverforgotpassword'));
    expect(sent.last.bodyFields,
        {'user_phone': '9100000001', 'password': 'NewPass123'});
  });

  loginTest('forgot password: identifier, OTP, new password', (t) async {
    await open(t, const ForgotPasswordScreen());
    await t.tap(button('Send OTP'));
    await settle(t);
    expect(find.text('Please enter the mobile number'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), 'ann@cust.test');
    await t.tap(button('Send OTP'));
    await settle(t);
    expect(sent, isEmpty);

    answers['forgot_password_driver'] = (
      200,
      {'status': true, 'message': 'If registered, sent', 'resend_after': 60}
    );
    await t.enterText(find.byType(TextFormField), '9100000001');
    await t.tap(button('Send OTP'));
    await settle(t);
    expect(find.text('If registered, sent'), findsOneWidget);
    expect(find.textContaining('Resend OTP in'), findsOneWidget);

    answers['forgot_password_verify_driver'] =
        (200, {'status': true, 'message': 'ok', 'reset_token': 'grant'});
    await t.enterText(find.byType(TextFormField), '123456');
    await t.tap(button('Verify OTP'));
    await settle(t);

    await t.enterText(find.byType(TextFormField).first, 'short1');
    await t.enterText(find.byType(TextFormField).last, 'other');
    await t.tap(button('Save Password'));
    await settle(t);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(sent.length, 2);

    answers['reset_password_driver'] =
        (200, {'status': true, 'message': 'Password changed'});
    await t.enterText(find.byType(TextFormField).first, 'NewPass123');
    await t.enterText(find.byType(TextFormField).last, 'NewPass123');
    await t.tap(button('Save Password'));
    await settle(t);
    expect(sent.last.bodyFields['reset_token'], 'grant');
    expect(sent.last.bodyFields['password'], 'NewPass123');
  });

  loginTest('signup: the OTP check gives the token for the form', (t) async {
    await open(t, SignupOtpScreen(mobile: '9100000001'));
    answers['api_driver_register_verify_otp'] =
        (200, {'status': true, 'message': 'ok', 'signup_token': 'st'});
    await t.enterText(find.byType(TextFormField), '123456');
    await t.pump();
    await t.tap(find.textContaining(RegExp('verify', caseSensitive: false)).last);
    await settle(t);
    expect(
        t.widget<SignUpScr>(find.byType(SignUpScr)).signupToken, 'st');
    // The wide font of the tests does not fit one row of the form.
    t.takeException();
    expect(find.byType(PasswordField), findsNWidgets(2));
  });

  loginTest('an ended session logs the driver out once, with a message',
      (t) async {
    await AuthSession.save('old');
    SharedPreferences.setMockInitialValues({'userId': '77'});
    answers['x'] = (
      401,
      {'status': false, 'message': 'Please log in', 'auth_error': 'expired'}
    );
    final url = Uri.parse('${serverRoot}api/driver/x');
    final both = Future.wait([http.post(url), http.post(url)]);
    await settle(t);
    await both;
    expect(ended, ['Please log in']);
    expect(AuthSession.token, isNull);
    expect((await SharedPreferences.getInstance()).getString('userId'), isNull);
  });

  loginTest('the token goes to our server and nowhere else', (t) async {
    await AuthSession.save('tok-77');
    final all = Future.wait([
      http.post(Uri.parse('${baseUrl}profile')),
      http.get(Uri.parse('https://example.com/maps?u=$serverRoot')),
    ]);
    await settle(t);
    await all;
    expect(sent.first.headers['Authorization'], 'Bearer tok-77');
    expect(sent.last.headers.containsKey('Authorization'), isFalse);
  });

  loginTest('logout ends the session on the phone and on the server',
      (t) async {
    await AuthSession.save('tok-77');
    curUserId = '77';
    Common.logoutApi();
    expect(AuthSession.token, isNull);
    await settle(t);
    expect(sent.single.url.pathSegments.last, 'logout');
    expect(sent.single.headers['Authorization'], 'Bearer tok-77');
  });

  loginTest('an old login without a token has to log in again', (t) async {
    SharedPreferences.setMockInitialValues({'userId': '77'});
    await open(t, const LoginScreen());
    await settle(t);
    expect(find.text('HOME PAGE'), findsNothing);
    expect(find.text('Please log in again to continue.'), findsOneWidget);
  });
}
