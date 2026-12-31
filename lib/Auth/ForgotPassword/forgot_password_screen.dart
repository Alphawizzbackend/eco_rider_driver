import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/ApiBaseHelper.dart';
import '../../utils/colors.dart';
import '../../utils/constant.dart';
import '../../utils/new_utils/ui.dart';
import '../../utils/test_otp.dart';
import '../auth_widgets.dart';
import 'package:pristine_andaman_driver/utils/validators.dart';

/// Sets a new password in three steps: mobile number, OTP, new password.
/// Also for drivers who never had a password in this app.
class ForgotPasswordScreen extends StatefulWidget {
  final String identifier;

  const ForgotPasswordScreen({Key? key, this.identifier = ''})
      : super(key: key);

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _identifierC = TextEditingController(text: widget.identifier);
  final _otpC = TextEditingController();
  final _passwordC = TextEditingController();
  final _confirmC = TextEditingController();

  int _step = 0;
  bool _loading = false;
  String? _error;
  String _sentMessage = '';
  String _resetToken = '';

  /// Tests on the old server, which does not have the addresses for this page.
  bool _oldServer = false;
  int _wait = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _identifierC.dispose();
    _otpC.dispose();
    _passwordC.dispose();
    _confirmC.dispose();
    super.dispose();
  }

  void _startWait(int seconds) {
    _timer?.cancel();
    _wait = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  }

  /// The answer when it was a success, else null. The error is then shown.
  Future<Map?> _post(String endpoint, Map<String, String> data,
      {Future<Map> Function()? onMissing}) async {
    if (_loading) return null;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    Map response;
    try {
      response = await ApiBaseHelper()
          .postAPICall(Uri.parse(baseUrl).resolve(endpoint), data);
      // The old server answers an unknown address with an error page.
      if (!kReleaseMode &&
          onMissing != null &&
          response['message'] == 'Something went wrong') {
        response = await onMissing();
      }
    } catch (_) {
      response = {'message': 'Something Went Wrong'};
    }
    if (!mounted) return null;
    setState(() => _loading = false);
    if (response['status'] == true) return response;
    setState(() {
      _error = response['message'].toString();
      if (response['wait'] is int) _startWait(response['wait']);
      if (response['expired'] == true) {
        _step = 0;
        _otpC.clear();
      }
    });
    return null;
  }

  /// "+91 98765 43210" is the same number as "9876543210".
  String get _identifier => Validators.mobileDigits(_identifierC.text);

  Future<void> _sendOtp() async {
    _oldServer = false;
    final response = await _post(
        'forgot_password_driver', {'identifier': _identifier},
        onMissing: () async {
      _oldServer = true;
      return await ApiBaseHelper()
          .postAPICall(Uri.parse(baseUrl + 'send_otp_driver'), {
        'user_phone': _identifier,
        'fcm_id': await currentFcmToken(),
      });
    });
    if (response == null) return;
    setState(() {
      _step = 1;
      _otpC.clear();
      _sentMessage = response['message'].toString();
      _startWait(response['resend_after'] is int ? response['resend_after'] : 60);
    });
  }

  Future<void> _verifyOtp() async {
    final otp = _otpC.text.trim();
    final response = _oldServer
        ? await _post('verify_otp_driver',
            {'user_phone': _identifier, 'otp': otp, 'device_id': ''})
        : await _post('forgot_password_verify_driver',
            {'identifier': _identifier, 'otp': otp});
    if (response == null) return;
    setState(() {
      _step = 2;
      _resetToken = response['reset_token'].toString();
    });
  }

  Future<void> _savePassword() async {
    final response = _oldServer
        ? await _post(
            '${serverRoot}api/Authentication/api_driverforgotpassword',
            {'user_phone': _identifier, 'password': _passwordC.text})
        : await _post('reset_password_driver', {
            'reset_token': _resetToken,
            'password': _passwordC.text,
            'confirm_password': _confirmC.text,
          });
    if (response == null) return;
    UI.setSnackBar(response['message'].toString(), context,
        color: Colors.green);
    Navigator.pop(context);
  }

  void _next() {
    if (!_formKey.currentState!.validate()) return;
    [_sendOtp, _verifyOtp, _savePassword][_step]();
  }

  void _back() {
    if (_step == 0) {
      Navigator.pop(context);
    } else {
      setState(() {
        _step = 0;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0 && !_loading,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_loading) _back();
      },
      child: Form(
        key: _formKey,
        child: AuthPage(
          image: 'assets/login.png',
          showBack: true,
          onBack: _loading ? () {} : _back,
          children: [
            Text(
              ['Forgot Password', 'Enter OTP', 'New Password'][_step],
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              [
                'Enter your registered mobile number. We will send you an OTP.',
                _sentMessage,
                'Use at least 8 characters with a letter and a number. You will be logged out on every device.',
              ][_step],
              style: const TextStyle(fontSize: 14, color: Color(0xFF757575)),
            ),
            const SizedBox(height: 24),
            AuthError(_error),
            ...[_identifierStep, _otpStep, _passwordStep][_step](),
            const SizedBox(height: 28),
            AuthButton(
              title: ['Send OTP', 'Verify OTP', 'Save Password'][_step],
              loading: _loading,
              onTap: _next,
            ),
            if (_step == 1) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _wait > 0 || _loading ? null : _sendOtp,
                  child: Text(
                    _wait > 0 ? 'Resend OTP in $_wait s' : 'Resend OTP',
                    style: TextStyle(
                        color: _wait > 0
                            ? Colors.grey
                            : MyColorName.primaryLite,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _identifierStep() => [
        TextFormField(
          key: const ValueKey('identifier'),
          controller: _identifierC,
          keyboardType: TextInputType.phone,
          inputFormatters: Validators.mobileInput,
          cursorColor: MyColorName.primaryLite,
          decoration:
              authDecoration('Mobile Number', Icons.phone_outlined),
          onFieldSubmitted: (_) => _next(),
          validator: Validators.mobile,
        ),
      ];

  List<Widget> _otpStep() => [
        const Center(child: TestOtpBox()),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('otp'),
          controller: _otpC,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: otpLength,
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 22, letterSpacing: 10, fontWeight: FontWeight.bold),
          cursorColor: MyColorName.primaryLite,
          decoration:
              authDecoration('$otpLength-digit OTP', Icons.sms_outlined),
          onFieldSubmitted: (_) => _next(),
          validator: (value) => (value ?? '').length == otpLength
              ? null
              : 'Please enter the $otpLength-digit OTP',
        ),
      ];

  List<Widget> _passwordStep() => [
        PasswordField(
          key: const ValueKey('password'),
          controller: _passwordC,
          hint: 'New Password',
          autofillHints: const [AutofillHints.newPassword],
          validator: validateNewPassword,
        ),
        const SizedBox(height: 12),
        PasswordField(
          key: const ValueKey('confirm'),
          controller: _confirmC,
          hint: 'Confirm Password',
          autofillHints: const [AutofillHints.newPassword],
          onSubmitted: (_) => _next(),
          validator: (value) {
            if ((value ?? '').isEmpty) return 'Please Enter Confirm Password';
            return value == _passwordC.text ? null : 'Passwords do not match';
          },
        ),
      ];
}
