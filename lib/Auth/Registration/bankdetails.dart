import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pristine_andaman_driver/Auth/Login/UI/LoginScreen.dart';
import 'package:pristine_andaman_driver/utils/constant.dart';

import '../../Api/CustomSnackbar.dart';
import '../../Api/CustomeButton.dart';
import '../../Api/apihelper.dart';
import '../../utils/PushNotificationService.dart';
import '../../utils/colors.dart';
import 'signup_draft.dart';

class BankDetailsScr extends StatefulWidget {
  String? name;
  String? email;
  String? password;
  String? signupToken;
  String? mobile;
  String? gender;
  String? experience;
  String? adharf;
  String? adharb;
  String? profileimage;
  String? policeimage;
  String? contact;
  String? emergencycontact;
  String? emergencyemail;
  String? emergencyemailmain;
  String? licenseFrontImage;
  String? licenseBackImage;
  String? dob;
  String? edob;
  String? alcohal;
  String? address;
  String? state;
  String? city;
  String? pincode;
  String? region;
  String? licenseNo;
  final SignupDraft draft;

  BankDetailsScr(
      {Key,
      key,
      this.name,
      this.email,
      this.password,
      this.signupToken,
      this.mobile,
      this.gender,
      this.experience,
      this.adharf,
      this.adharb,
      this.licenseFrontImage,
      this.licenseBackImage,
      this.dob,
      this.edob,
      this.profileimage,
      this.policeimage,
      this.contact,
      this.emergencycontact,
      this.emergencyemail,
      this.emergencyemailmain,
      this.alcohal,
      this.address,
      this.state,
      this.city,
      this.pincode,
      this.region,
      this.licenseNo,
      required this.draft});

  @override
  State<BankDetailsScr> createState() => _BankDetailsScrState();
}

class _BankDetailsScrState extends State<BankDetailsScr> {
  bool isLoading = false;
  bool _checked = false;
  final _formKey = GlobalKey<FormState>();

  String _toApiDate(String? value) {
    if (value == null || value.trim().isEmpty) return '';
    final trimmed = value.trim();
    const apiFormat = 'yyyy-MM-dd';
    const inputFormats = [
      'dd-MM-yyyy',
      'dd-MM-yy',
      'dd/MM/yyyy',
      'dd/MM/yy',
      'yyyy-MM-dd',
    ];
    for (final format in inputFormats) {
      try {
        return DateFormat(apiFormat).format(DateFormat(format).parse(trimmed));
      } catch (_) {}
    }
    try {
      return DateFormat(apiFormat).format(DateTime.parse(trimmed));
    } catch (_) {
      return trimmed;
    }
  }

  late final banknameC = widget.draft.bankName;
  late final accountNumberC = widget.draft.accountNumber;
  late final referralNumberc = widget.draft.referralCode;
  late final ifscC = widget.draft.ifsc;
  late final upiIdC = widget.draft.upiId;
  var lat;
  var long;
  Position? currentLocation;

  // ── Themed input decoration helper ─────────────────────────────────────────
  InputDecoration _dec(String label, IconData icon, {bool req = true}) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: MyColorName.primaryLite, size: 20),
      label: RichText(
        text: TextSpan(
          text: label,
          style: const TextStyle(fontSize: 13, color: Color(0xFF9E9E9E)),
          children: req
              ? const [
                  TextSpan(text: ' *', style: TextStyle(color: Colors.red))
                ]
              : [],
        ),
      ),
      filled: true,
      fillColor: Colors.white,
      counterText: '',
      errorMaxLines: 3,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide:
            const BorderSide(color: MyColorName.primaryLite, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
    );
  }

  // ── Step progress indicator ─────────────────────────────────────────────────
  Widget _stepIndicator(int currentStep) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(3, (i) {
          final bool active = i == currentStep;
          final bool done = i < currentStep;
          return Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: active ? 36 : 30,
                width: active ? 36 : 30,
                decoration: BoxDecoration(
                  color: (active || done)
                      ? MyColorName.primaryLite
                      : const Color(0xFFE0E0E0),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: done
                      ? const Icon(Icons.check, color: Colors.white, size: 14)
                      : Text(
                          (i + 1).toString(),
                          style: TextStyle(
                            color:
                                active ? Colors.white : const Color(0xFF9E9E9E),
                            fontWeight: FontWeight.bold,
                            fontSize: active ? 15 : 13,
                          ),
                        ),
                ),
              ),
              if (i < 2)
                Container(
                  width: 40,
                  height: 2,
                  color:
                      done ? MyColorName.primaryLite : const Color(0xFFE0E0E0),
                ),
            ],
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Going back while the request runs would hide its result.
    return PopScope(
      canPop: !isLoading,
      child: Scaffold(
        body: Form(
          key: _formKey,
          // After a failed check, each error goes away as soon as it is fixed.
          autovalidateMode:
              _checked ? AutovalidateMode.always : AutovalidateMode.disabled,
          child: Stack(
            children: [
              customAuthDegine(context, "assets/sign up.png"),
              Container(
                margin: EdgeInsets.only(
                    top: MediaQuery.of(context).size.height * 0.33),
                height: MediaQuery.of(context).size.height * 0.69,
                width: MediaQuery.of(context).size.width,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: const BoxDecoration(
                  color: Color(0xffF6F6F6),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(30),
                    topRight: Radius.circular(30),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _stepIndicator(2),
                      Row(
                        children: const [
                          Text(
                            'Bank Details',
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // ── Bank Name ─────────────────────────────────────────
                      TextFormField(
                        controller: banknameC,
                        textCapitalization: TextCapitalization.words,
                        decoration: _dec('Bank Name', Icons.account_balance),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty)
                            return 'Please Enter Bank Name';
                          final v = value.trim();
                          if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v))
                            return 'Bank Name must contain only letters';
                          if (v.length < 3)
                            return 'Please enter a valid Bank Name';
                          // reject if all characters are the same (e.g. "aaaaaaa")
                          if (RegExp(r'^(.)\1+$')
                              .hasMatch(v.replaceAll(' ', '')))
                            return 'Please enter a valid Bank Name';
                          if (v
                              .split(RegExp(r'\s+'))
                              .every((w) => w.length < 2))
                            return 'Please enter the full Bank Name';
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),

                      // ── Account Number ────────────────────────────────────
                      TextFormField(
                        keyboardType: TextInputType.number,
                        controller: accountNumberC,
                        maxLength: 18,
                        decoration: _dec(
                            'Account Number', Icons.account_balance_wallet),
                        validator: (value) {
                          if (value == null || value.isEmpty)
                            return 'Please Enter Account Number';
                          if (!RegExp(r'^[0-9]+$').hasMatch(value))
                            return 'Account Number must contain only digits';
                          if (value.length < 9)
                            return 'Account Number must be at least 9 digits';
                          if (value.length > 18)
                            return 'Account Number must not exceed 18 digits';
                          // reject all same digits (e.g. 111111111, 000000000)
                          if (RegExp(r'^(.)\1+$').hasMatch(value))
                            return 'Please enter a valid Account Number';
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),

                      // ── IFSC Code ─────────────────────────────────────────
                      TextFormField(
                        maxLength: 11,
                        textCapitalization: TextCapitalization.characters,
                        controller: ifscC,
                        decoration:
                            _dec('IFSC Code', Icons.account_balance_outlined),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty)
                            return 'Please Enter IFSC Code';
                          final v = value.trim().toUpperCase();
                          if (v.length != 11)
                            return 'IFSC Code must be exactly 11 characters';
                          if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(v))
                            return 'Invalid IFSC (e.g. SBIN0001234 — 4 letters, 0, 6 alphanumeric)';
                          // reject all same chars after prefix
                          final suffix = v.substring(5);
                          if (RegExp(r'^(.)\1+$').hasMatch(suffix))
                            return 'Please enter a valid IFSC Code';
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),

                      // ── UPI Id ────────────────────────────────────────────
                      TextFormField(
                        maxLength: 50,
                        controller: upiIdC,
                        decoration: _dec('UPI Id', Icons.payment, req: false),
                        validator: (value) {
                          if (value != null && value.trim().isNotEmpty) {
                            final v = value.trim();
                            // UPI format: localpart@psp  (e.g. name@okaxis, 9876543210@paytm)
                            if (!RegExp(r'^[a-zA-Z0-9.\-_]{2,}@[a-zA-Z]{2,}$')
                                .hasMatch(v))
                              return 'Invalid UPI ID — format: name@bank (e.g. abc@okaxis)';
                            final parts = v.split('@');
                            if (parts[0].length < 2)
                              return 'UPI ID handle is too short';
                            if (parts[1].length < 2)
                              return 'UPI bank suffix is too short';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),

                      // ── Referral Code ─────────────────────────────────────
                      TextFormField(
                        maxLength: 18,
                        controller: referralNumberc,
                        decoration: _dec(
                            'Referral Code (Optional)', Icons.card_giftcard,
                            req: false),
                      ),
                      const SizedBox(height: 32),

                      // ── Sign Up button ────────────────────────────────────
                      InkWell(
                        onTap: () {
                          if (isLoading) return;
                          closeKeyboard();
                          setState(() => _checked = true);
                          if (validateSignupForm(_formKey)) {
                            signUp();
                          }
                        },
                        child: !isLoading
                            ? Container(
                                height: 52,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    color: MyColorName.primaryLite),
                                child: const Center(
                                  child: Text(
                                    "Sign Up",
                                    style: TextStyle(
                                        color: Colors.white, fontSize: 18),
                                  ),
                                ),
                              )
                            : LoadingWidget(context),
                      ),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
              const SignupBackButton(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> signUp() async {
    setState(() {
      isLoading = true;
    });
    var param = {
      'user_fullname': widget.name.toString(),
      'user_phone': widget.mobile.toString(),
      'emergency_contact1': widget.contact.toString(),
      'emergency_contact2': widget.emergencycontact.toString(),
      'emergency_contact1_email': widget.emergencyemail.toString(),
      'emergency_contact2_email': widget.emergencyemailmain.toString(),
      'user_email': widget.email.toString(),
      'password': widget.password ?? '',
      // The first step already compared both fields
      'confirm_password': widget.password ?? '',
      'signup_token': widget.signupToken ?? '',
      'gender': widget.gender.toString(),
      'driving_exp': widget.experience.toString(),
      'driver_console_alcohal': widget.alcohal.toString(),
      'current_address': widget.address.toString(),
      'region': widget.region.toString(),
      'state': widget.state.toString(),
      'city': widget.city.toString(),
      'pin_code': widget.pincode.toString(),
      'bank_name': banknameC.text.trim(),
      'account_number': accountNumberC.text.toString(),
      'license_no': widget.licenseNo.toString(),
      'ifsc_code': ifscC.text.trim().toUpperCase(),
      'upi_id': upiIdC.text.trim(),
      'longitude': long?.toString() ?? '',
      'latitude': lat?.toString() ?? '',
      'dob': _toApiDate(widget.dob),
      'friends_code': referralNumberc.text.trim(),
      'driving_expire': _toApiDate(widget.edob)
    };

    List<Map<String, dynamic>> imagefile = [
      {"key": "user_image", "filePath": widget.profileimage.toString()},
      {
        "key": "police_verification_document",
        "filePath": widget.policeimage.toString()
      },
      {"key": "aadhar_card_f", "filePath": widget.adharf.toString()},
      {"key": "aadhar_card_b", "filePath": widget.adharb.toString()},
      {
        "key": "driving_licence_photo",
        "filePath": widget.licenseFrontImage.toString()
      },
      if (widget.licenseBackImage != null)
        {
          "key": "driving_licence_photo_back",
          "filePath": widget.licenseBackImage.toString()
        },
    ];

    try {
      final getData =
          await apiBaseHelper.postMultipartAPICall(signupurl, param, imagefile);
      if (!mounted) return;
      setState(() => isLoading = false);
      final bool success = getData['status'] == true;
      final String msg =
          getData['message']?.toString() ?? 'Something went wrong';
      if (success == true) {
        Fluttertoast.showToast(msg: "${msg}");
        Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => LoginScreen()),
            (route) => false);
      } else {
        Fluttertoast.showToast(msg: "${msg}");
        // customSnackbar(context, msg);
      }
//       if (success) {
//         print('PrintData:_____${success}______');
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text(msg),
//             backgroundColor: Colors.green,
//             duration: const Duration(seconds: 2),
//           ),
//         );
//         await Future.delayed(const Duration(milliseconds: 600));
//         // if (!mounted) return;
//         Navigator.push(
//             context, MaterialPageRoute(builder: (context) => LoginScreen()));
// // Navigator.of(context).pushAndRemoveUntil(
// //           MaterialPageRoute(builder: (_) => LoginScreen()),
// //           (Route<dynamic> route) => false,
// //         );
//       } else {
//         print("asdghsdgahsghagdas");
//         customSnackbar(context, msg);
//       }
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        Fluttertoast.showToast(msg: "Something went wrong. Please try again.");
        // customSnackbar(context, 'Something went wrong. Please try again.');
      }
    }
  }

  Future getUserCurrentLocation() async {
    var status = await Permission.location.request();
    if (!status.isGranted) return; // The location is optional here.
    try {
      await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.high)
          .then((position) {
        if (mounted)
          setState(() {
            currentLocation = position;
            lat = currentLocation?.latitude;
            long = currentLocation?.longitude;
          });
      });
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    getUserCurrentLocation();
  }
}
