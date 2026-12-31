import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:pristine_andaman_driver/utils/constant.dart';
import 'package:pristine_andaman_driver/utils/new_utils/ui.dart';
import 'package:sizer/sizer.dart';

import '../../utils/ApiBaseHelper.dart';
import '../../utils/Session.dart';
import '../../utils/colors.dart';
import '../../utils/test_otp.dart';
import '../auth_widgets.dart';
import 'signUp.dart';
import 'package:pristine_andaman_driver/utils/validators.dart';

class SignupOtpScreen extends StatefulWidget {
  final String mobile;

  SignupOtpScreen({required this.mobile});

  @override
  State<SignupOtpScreen> createState() => _SignupOtpScreenState();
}

class _SignupOtpScreenState extends State<SignupOtpScreen> {
  final TextEditingController _otpController = TextEditingController();
  int _secondsRemaining = 60;
  Timer? _timer;
  bool loading = false;
  bool _resendLoading = false;
  bool isNetwork = false;
  bool _disposed = false;

  void _startTimer([int seconds = 60]) {
    _timer?.cancel();
    _secondsRemaining = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_secondsRemaining > 0) {
          _secondsRemaining--;
        } else {
          timer.cancel();
        }
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  void verifyAndProceed() async {
    setState(() => loading = true);
    try {
      isNetwork = await isNetworkAvailable();
      if (_disposed || !mounted) return;
      if (!isNetwork) {
        setState(() => loading = false);
        UI.setSnackBar("No Internet Connection", context);
        return;
      }
      // The server checks the OTP and gives a token, which the signup needs.
      final data = await ApiBaseHelper().postAPICall(
          Uri.parse(
              '${serverRoot}api/Authentication/api_driver_register_verify_otp'),
          {'user_phone': widget.mobile, 'otp': _otpController.text});
      if (_disposed || !mounted) return;
      setState(() => loading = false);
      if (data['status'] != true) {
        _otpController.clear();
        UI.setSnackBar(data['message'].toString(), context);
        return;
      }
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
            builder: (_) => SignUpScr(
                mobile: widget.mobile,
                signupToken: data['signup_token'].toString())),
        (route) => route.isFirst,
      );
    } catch (e) {
      if (!_disposed && mounted) {
        setState(() => loading = false);
        UI.setSnackBar("Something went wrong", context);
      }
    }
  }

  void resendOtp() async {
    setState(() => _resendLoading = true);
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse(
            '${serverRoot}api/Authentication/api_driver_register_send_otp'),
      );
      request.fields.addAll({'user_phone': widget.mobile});
      final response = await request.send().timeout(Duration(seconds: timeOut));
      final body = await response.stream.bytesToString();
      final data = TestOtp.read(json.decode(body));
      if (_disposed || !mounted) return;
      if (data['status'] == true) {
        _otpController.clear();
        _startTimer(data['resend_after'] is int ? data['resend_after'] : 60);
        setState(() {});
        UI.setSnackBar('OTP resent successfully', context, color: Colors.green);
      } else {
        if (data['wait'] is int) setState(() => _startTimer(data['wait']));
        UI.setSnackBar(data['message'] ?? 'Failed to resend OTP', context);
      }
    } catch (e) {
      if (!_disposed && mounted)
        UI.setSnackBar("Something went wrong", context);
    } finally {
      if (!_disposed && mounted) setState(() => _resendLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final double imgSize = size.width * 0.60;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: InkWell(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
        ),
        elevation: 0,
        centerTitle: true,
        backgroundColor: MyColorName.primaryLite,
        title: Text(
          "OTP VERIFICATION",
          style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.white),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 6.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(height: 2.h),
              Center(
                child: Image.asset(
                  "assets/otp_verify.png",
                  height: imgSize,
                  width: imgSize,
                  fit: BoxFit.contain,
                ),
              ),
              SizedBox(height: 2.h),
              // Text(
              //   'Enter OTP',
              //   style: TextStyle(
              //     fontSize: 18.sp,
              //     fontWeight: FontWeight.w900,
              //     color: theme.textTheme.bodyLarge?.color ?? Colors.black,
              //   ),
              // ),
              SizedBox(height: 1.h),
              Text(
                'Enter the $otpLength-digit OTP sent to your mobile number.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.sp,
                  color: const Color(0xFF9E9E9E),
                  height: 1.5,
                ),
              ),
              SizedBox(height: 0.8.h),
              Text(
                '+91 ${widget.mobile}',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: MyColorName.primaryLite,
                ),
              ),
              SizedBox(height: 1.h),
              const TestOtpBox(),
              SizedBox(height: 2.5.h),

              // ── OTP PinCode ───────────────────────────────────────────────
              PinCodeTextField(
                appContext: context,
                length: otpLength,
                inputFormatters: Validators.digits(otpLength),
                keyboardType: TextInputType.number,
                controller: _otpController,
                // Disposed by this screen.
                autoDisposeControllers: false,
                cursorColor: MyColorName.primaryLite,
                enableActiveFill: true,
                animationType: AnimationType.fade,
                validator: (value) {
                  if ((value ?? '').length < otpLength) {
                    return "Enter $otpLength-digit OTP";
                  }
                  return null;
                },
                pinTheme: PinTheme(
                  shape: PinCodeFieldShape.box,
                  borderRadius: BorderRadius.circular(12),
                  fieldHeight: size.width * 0.12,
                  fieldWidth: size.width * 0.12,
                  activeColor: MyColorName.primaryLite,
                  activeFillColor: Colors.white,
                  selectedColor: MyColorName.primaryLite,
                  selectedFillColor: const Color(0xFFFFF3EE),
                  inactiveColor: const Color(0xFFE0E0E0),
                  inactiveFillColor: const Color(0xFFF6F6F6),
                  disabledColor: const Color(0xFFE0E0E0),
                  borderWidth: 1.5,
                ),
                textStyle: TextStyle(
                  color: theme.textTheme.bodyLarge?.color ?? Colors.black,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 2.5.h),

              // ── Verify / loading ──────────────────────────────────────────
              if (!loading) ...[
                GestureDetector(
                  onTap: () {
                    if (_otpController.text.isEmpty ||
                        _otpController.text.length != otpLength) {
                      UI.setSnackBar("Please Enter Valid OTP", context);
                      return;
                    }
                    verifyAndProceed();
                  },
                  child: Container(
                    height: 6.h,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: MyColorName.primaryLite,
                    ),
                    child: Center(
                      child: Text(
                        'VERIFY OTP',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 2.h),
                Center(
                  child: _secondsRemaining > 0
                      ? RichText(
                          text: TextSpan(
                            text: "Resend OTP in ",
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: 16.sp,
                            ),
                            children: [
                              TextSpan(
                                text: "$_secondsRemaining s",
                                style: const TextStyle(
                                  color: MyColorName.primaryLite,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        )
                      : _resendLoading
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                  color: MyColorName.primaryLite,
                                  strokeWidth: 2),
                            )
                          : GestureDetector(
                              onTap: resendOtp,
                              child: Text(
                                'Resend OTP',
                                style: TextStyle(
                                  color: MyColorName.primaryLite,
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                ),
                SizedBox(height: 4.h),
              ] else
                Padding(
                  padding: EdgeInsets.only(top: 2.h),
                  child: const SizedBox(
                    height: 36,
                    width: 36,
                    child: CircularProgressIndicator(
                        color: MyColorName.primaryLite, strokeWidth: 3),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
