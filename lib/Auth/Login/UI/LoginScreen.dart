import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pristine_andaman_driver/Auth/ForgotPassword/forgot_password_screen.dart';
import 'package:pristine_andaman_driver/Auth/Registration/signup_phone_screen.dart';
import 'package:pristine_andaman_driver/Auth/auth_widgets.dart';
import 'package:pristine_andaman_driver/DrawerPages/Profile/my_profile.dart';

import '../../../utils/ApiBaseHelper.dart';
import '../../../utils/Session.dart' hide validateEmail;
import '../../../utils/auth_session.dart';
import '../../../utils/colors.dart';
import '../../../utils/common.dart';
import '../../../utils/constant.dart';
import '../../../utils/new_utils/ui.dart';
import '../../Verification/UI/verification_page.dart';
import 'package:pristine_andaman_driver/utils/validators.dart';

/// Login with mobile number and OTP, or with email and password.
class LoginScreen extends StatefulWidget {
  /// Why the driver has to log in again, for example an expired session.
  final String? notice;

  const LoginScreen({Key? key, this.notice}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _mobileKey = GlobalKey<FormState>();
  final _emailKey = GlobalKey<FormState>();
  final mobilecontroller = TextEditingController();
  final emailC = TextEditingController();
  final passwordC = TextEditingController();
  final ApiBaseHelper apiBase = ApiBaseHelper();

  bool _hasInternet = true;
  bool _byEmail = false;
  bool isLoading = false;
  late String? _error = widget.notice;

  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  @override
  void dispose() {
    mobilecontroller.dispose();
    emailC.dispose();
    passwordC.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    changePage();
    _checkConnectivity();
  }

  Future<void> _checkConnectivity() async {
    final result = await isNetworkAvailable();
    setState(() => _hasInternet = result);
  }

  /// Opens the app directly when this phone is still logged in.
  changePage() async {
    await App.init();
    await AuthSession.load();
    if (!mounted) return;

    final userId = App.localStorage.getString("userId");
    final profileId = App.localStorage.getString("userProfileId");
    if (userId == null && profileId == null) return;
    if (AuthSession.token == null) {
      // Logged in with an older version of the app, which had no login token.
      await App.localStorage.remove("userId");
      await App.localStorage.remove("userProfileId");
      setState(() => _error = 'Please log in again to continue.');
      return;
    }
    if (userId != null) {
      curUserId = userId;
      Navigator.popAndPushNamed(context, "/");
    } else {
      curUserId = profileId;
      Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => MyProfilePage()),
          (route) => false);
    }
  }

  Widget _buildNoInternet() {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_off_rounded,
                  size: 80, color: MyColorName.primaryLite),
              const SizedBox(height: 24),
              Text(
                'No Internet Connection',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Please turn on your internet and tap Refresh to continue.',
                style: TextStyle(fontSize: 15, color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: 200,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MyColorName.primaryLite,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.refresh, color: Colors.white),
                  label: const Text(
                    'Refresh',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                  onPressed: _checkConnectivity,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _methodTab(String title, IconData icon, bool byEmail) {
    final selected = _byEmail == byEmail;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: isLoading || selected
              ? null
              : () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  setState(() {
                    _byEmail = byEmail;
                    _error = null;
                  });
                },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 44,
            decoration: BoxDecoration(
              color: selected ? MyColorName.primaryLite : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 18, color: selected ? Colors.white : Colors.black54),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : Colors.black54,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasInternet) {
      return _buildNoInternet();
    }
    return AuthPage(
      image: "assets/login.png",
      children: [
        const Text(
          'Login',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE0E0E0)),
          ),
          child: Row(
            children: [
              _methodTab('Mobile OTP', Icons.sms_outlined, false),
              _methodTab('Email & Password', Icons.email_outlined, true),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AuthError(_error),
        _byEmail ? _emailForm() : _mobileForm(),
        const SizedBox(height: 32),
        InkWell(
          onTap: isLoading
              ? null
              : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SignupPhoneScreen(),
                    ),
                  );
                },
          child: Center(
              child: Wrap(
            children: const [
              Text(
                "Don't have an account?",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              Text(
                " Sign Up",
                style: TextStyle(
                    color: MyColorName.primaryLite,
                    fontSize: 15,
                    fontWeight: FontWeight.bold),
              ),
            ],
          )),
        ),
      ],
    );
  }

  Widget _mobileForm() {
    return Form(
      key: _mobileKey,
      child: Column(
        children: [
          TextFormField(
            controller: mobilecontroller,
            keyboardType: TextInputType.number,
            inputFormatters: Validators.mobileInput,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            cursorColor: MyColorName.primaryLite,
            decoration: authDecoration('Mobile Number', Icons.call),
            onFieldSubmitted: (_) => loginUser(),
            validator: validateMobile,
          ),
          const SizedBox(height: 28),
          AuthButton(title: 'Send OTP', loading: isLoading, onTap: loginUser),
        ],
      ),
    );
  }

  Widget _emailForm() {
    return Form(
      key: _emailKey,
      child: AutofillGroup(
        child: Column(
          children: [
            TextFormField(
              controller: emailC,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              cursorColor: MyColorName.primaryLite,
              decoration: authDecoration('Email', Icons.email),
              validator: validateEmail,
            ),
            const SizedBox(height: 12),
            PasswordField(
              controller: passwordC,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => loginWithPassword(),
              // The rules for new passwords are not checked here.
              validator: (value) =>
                  (value ?? '').isEmpty ? 'Please Enter Password' : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: isLoading ? null : _forgotPassword,
                child: const Text(
                  'Forgot Password?',
                  style: TextStyle(
                      color: MyColorName.primaryLite,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 8),
            AuthButton(
                title: 'Login', loading: isLoading, onTap: loginWithPassword),
          ],
        ),
      ),
    );
  }

  void _forgotPassword() {
    setState(() => _error = null);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ForgotPasswordScreen()),
    );
  }

  /// Sends one login request. Null when there is no answer to use.
  Future<Map?> _request(GlobalKey<FormState> form, String endpoint,
      Future<Map<String, String>> Function() data,
      {Future<Map> Function()? onMissing}) async {
    if (isLoading || !form.currentState!.validate()) return null;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      // Set before any await to block rapid re-taps
      isLoading = true;
      _error = null;
    });
    try {
      if (!await isNetworkAvailable()) {
        setState(() => _hasInternet = false);
        return null;
      }
      Map response =
          await apiBase.postAPICall(Uri.parse(baseUrl + endpoint), await data());
      // The old server answers an unknown address with an error page.
      if (!kReleaseMode &&
          onMissing != null &&
          response['message'] == 'Something went wrong') {
        response = await onMissing();
      }
      if (!mounted) return null;
      if (response['status'] == true) return response;
      if (!showWaitForApproval(context, response)) {
        setState(() => _error = response['message'].toString());
      }
    } catch (_) {
      setState(() => _error = 'Something Went Wrong');
    } finally {
      setState(() => isLoading = false);
    }
    return null;
  }

  /// Mobile + OTP, step 1.
  Future<void> loginUser() async {
    final mobile = mobilecontroller.text.trim();
    final response = await _request(
        _mobileKey, "send_otp_driver", () async => {"user_phone": mobile});
    if (response == null || !mounted) return;
    UI.setSnackBar(response['message'].toString(), context,
        color: Colors.green);
    navigateScreen(context, VerificationPage(mobile));
  }

  /// Email + password.
  Future<void> loginWithPassword() async {
    final response = await _request(
        _emailKey,
        "login_driver",
        () async => {
              "user_email": emailC.text.trim(),
              "password": passwordC.text,
              "device_id": await currentDeviceId(),
              "fcm_id": await currentFcmToken(),
            },
        // Tests on the old server, which has this login at another address.
        onMissing: () async => await apiBase.postAPICall(
                Uri.parse('${serverRoot}api/Authentication/api_driverlogin'), {
              "user_email": emailC.text.trim(),
              "password": passwordC.text,
              "firebaseToken": await currentFcmToken(),
            }));
    if (response == null || !mounted) return;
    TextInput.finishAutofillContext();
    await completeDriverLogin(context, response);
  }
}
