import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:pristine_andaman_driver/Auth/Verification/UI/verification_interactor.dart';
import 'package:pristine_andaman_driver/Components/button_custom.dart';
import 'package:pristine_andaman_driver/Theme/style.dart';
import 'package:pristine_andaman_driver/utils/ApiBaseHelper.dart';
import 'package:pristine_andaman_driver/Auth/auth_widgets.dart';
import 'package:pristine_andaman_driver/utils/Session.dart';
import 'package:pristine_andaman_driver/utils/auth_session.dart';
import 'package:pristine_andaman_driver/utils/colors.dart';
import 'package:pristine_andaman_driver/utils/constant.dart';
import 'package:pristine_andaman_driver/utils/new_utils/ui.dart';
import 'package:pristine_andaman_driver/utils/test_otp.dart';
import 'package:sizer/sizer.dart';
import 'package:pristine_andaman_driver/utils/validators.dart';

class VerificationUI extends StatefulWidget {
  final VerificationInteractor verificationInteractor;
  final String mobile;

  VerificationUI(this.verificationInteractor, this.mobile);

  @override
  _VerificationUIState createState() => _VerificationUIState();
}

class _VerificationUIState extends State<VerificationUI> {
  final TextEditingController _otpController = TextEditingController();

  var snackBar = SnackBar(
    content: Text('Can not Empty!'),
  );

  int _secondsRemaining = 60;
  Timer? _timer;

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
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final double imgSize = size.width * 0.60;

    return Scaffold(
      backgroundColor: Colors.white,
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
            color: Colors.white,
          ),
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
              Text(
                'OTP Verification',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 1.h),
              Text(
                'Enter the $otpLength-digit OTP sent to your mobile number.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.sp,
                  color: MyColorName.textColor,
                  height: 1.5,
                ),
              ),
              SizedBox(height: 1.h),
              Text(
                widget.mobile,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: MyColorName.primaryLite,
                ),
              ),
              const TestOtpBox(),
              SizedBox(height: 2.5.h),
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
                  color: Colors.black,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 2.5.h),
              if (!loading) ...[
                GestureDetector(
                  onTap: () {
                    if (_otpController.text.isEmpty ||
                        _otpController.text.length != otpLength) {
                      UI.setSnackBar("Please Enter Valid OTP", context);
                      return;
                    }
                    setState(() => loading = true);
                    loginUser();
                  },
                  child: ButtonCustom(title: 'VERIFY OTP'),
                ),
                SizedBox(height: 2.h),
                Center(
                  child: _secondsRemaining > 0
                      ? RichText(
                          text: TextSpan(
                            text: "Resend OTP in ",
                            style:
                                TextStyle(color: Colors.grey, fontSize: 16.sp),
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
                                strokeWidth: 2,
                                color: MyColorName.primaryLite,
                              ),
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
                    width: 36,
                    height: 36,
                    child: CircularProgressIndicator(
                      color: MyColorName.primaryLite,
                      strokeWidth: 3,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  ApiBaseHelper apiBase = new ApiBaseHelper();
  bool loading = false;
  bool _resendLoading = false;

  loginUser() async {
    try {
      if (!await isNetworkAvailable()) {
        if (mounted) UI.setSnackBar("No Internet Connection", context);
        return;
      }
      Map response =
          await apiBase.postAPICall(Uri.parse(baseUrl + "verify_otp_driver"), {
        "user_phone": widget.mobile.trim(),
        "otp": _otpController.text,
        "device_id": await currentDeviceId(),
        "fcm_id": await currentFcmToken(),
      });
      if (!mounted) return;
      if (response['status'] == true) {
        await completeDriverLogin(context, response);
      } else if (!showWaitForApproval(context, response)) {
        _otpController.clear();
        UI.setSnackBar(response['message'].toString(), context);
      }
    } catch (_) {
      if (mounted) UI.setSnackBar("Something Went Wrong", context);
    } finally {
      setState(() => loading = false);
    }
  }

  resendOtp() async {
    setState(() => _resendLoading = true);
    try {
      if (!await isNetworkAvailable()) {
        if (mounted) UI.setSnackBar("No Internet Connection", context);
        return;
      }
      Map response = await apiBase.postAPICall(
          Uri.parse(baseUrl + "send_otp_driver"),
          {"user_phone": widget.mobile.trim()});
      if (!mounted) return;
      if (response['status'] == true) {
        UI.setSnackBar('OTP resent successfully', context, color: Colors.green);
        _otpController.clear();
        setState(() => _startTimer(
            response['resend_after'] is int ? response['resend_after'] : 60));
      } else if (!showWaitForApproval(context, response)) {
        if (response['wait'] is int) {
          setState(() => _startTimer(response['wait']));
        }
        UI.setSnackBar(response['message'].toString(), context);
      }
    } catch (_) {
      if (mounted) UI.setSnackBar("Something Went Wrong", context);
    } finally {
      setState(() => _resendLoading = false);
    }
  }
}
