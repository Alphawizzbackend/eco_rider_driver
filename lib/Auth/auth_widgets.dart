import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../Api/CustomeButton.dart';
import '../DrawerPages/Profile/my_profile.dart';
import '../utils/auth_session.dart';
import '../utils/colors.dart';
import '../utils/common.dart';
import '../utils/constant.dart';
import '../utils/new_utils/ui.dart';
import '../utils/test_otp.dart';

int get otpLength => TestOtp.length;

String? validateMobile(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Please Enter Mobile Number';
  if (!RegExp(r'^[0-9]{10}$').hasMatch(v)) {
    return 'Please Enter Valid Mobile Number';
  }
  return null;
}

String? validateEmail(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Please Enter Email';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[a-zA-Z]{2,}$').hasMatch(v)) {
    return 'Please enter valid email (example@gmail.com)';
  }
  return null;
}

/// The same rules as on the server.
String? validateNewPassword(String? value) {
  final v = value ?? '';
  if (v.isEmpty) return 'Please Enter Password';
  if (v.length < 8) return 'Password must be at least 8 characters';
  if (v.length > 72) return 'Password must not be longer than 72 characters';
  if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
    return 'Password must contain at least one letter and one number';
  }
  return null;
}

InputDecoration authDecoration(String hint, IconData icon, {Widget? suffix}) {
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width));
  return InputDecoration(
    counterText: '',
    prefixIcon: Icon(icon, color: MyColorName.primaryLite, size: 20),
    suffixIcon: suffix,
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9E9E9E)),
    errorMaxLines: 3,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    enabledBorder: border(const Color(0xFFE0E0E0), 1),
    focusedBorder: border(MyColorName.primaryLite, 1.5),
    errorBorder: border(Colors.red, 1),
    focusedErrorBorder: border(Colors.red, 1.5),
  );
}

/// Password input with a button that shows or hides the text.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final String? Function(String?)? validator;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final InputDecoration Function(Widget suffix)? decoration;

  const PasswordField(
      {Key? key,
      required this.controller,
      this.hint = 'Password',
      this.validator,
      this.autofillHints,
      this.onSubmitted,
      this.decoration})
      : super(key: key);

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final toggle = IconButton(
      tooltip: _hidden ? 'Show password' : 'Hide password',
      icon: Icon(_hidden ? Icons.visibility_off : Icons.visibility,
          color: MyColorName.primaryLite, size: 20),
      onPressed: () => setState(() => _hidden = !_hidden),
    );
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      enableSuggestions: false,
      autocorrect: false,
      keyboardType: TextInputType.visiblePassword,
      autofillHints: widget.autofillHints,
      cursorColor: MyColorName.primaryLite,
      onFieldSubmitted: widget.onSubmitted,
      decoration: widget.decoration?.call(toggle) ??
          authDecoration(widget.hint, Icons.lock_outline, suffix: toggle),
      validator: widget.validator,
    );
  }
}

/// The orange button of the login and signup pages.
class AuthButton extends StatelessWidget {
  final String title;
  final bool loading;
  final VoidCallback onTap;

  const AuthButton(
      {Key? key,
      required this.title,
      required this.loading,
      required this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: loading ? null : onTap,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: MyColorName.primaryLite,
          disabledBackgroundColor: MyColorName.primaryLite.withOpacity(0.6),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: loading
            ? const SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2),
              )
            : Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class AuthError extends StatelessWidget {
  final String? message;

  const AuthError(this.message, {Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFB3261E), size: 18),
          const SizedBox(width: 8),
          Expanded(
              child: Text(message!,
                  style:
                      const TextStyle(color: Color(0xFFB3261E), fontSize: 13))),
        ],
      ),
    );
  }
}

/// The page layout of login, signup and forgot password.
class AuthPage extends StatelessWidget {
  final String image;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget> children;

  const AuthPage(
      {Key? key,
      required this.image,
      required this.children,
      this.showBack = false,
      this.onBack})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height;
    return Scaffold(
      body: Stack(
        children: [
          customAuthDegine(context, image),
          Container(
            margin: EdgeInsets.only(top: height * 0.33),
            height: height * 0.69,
            width: double.infinity,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 22),
                  ...children,
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
          if (showBack)
            Positioned(
              top: 0,
              left: 4,
              child: SafeArea(
                child: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_ios_new,
                      color: Colors.white),
                  onPressed: onBack ?? () => Navigator.maybePop(context),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<String> currentFcmToken() async {
  try {
    // The login must not wait for ever for the push service.
    return await FirebaseMessaging.instance
            .getToken()
            .timeout(const Duration(seconds: 8)) ??
        '';
  } catch (_) {
    return '';
  }
}

/// Stores the login and opens the right page. Used by both login methods.
Future<void> completeDriverLogin(BuildContext context, Map response) async {
  final id = response['data']['id'].toString();
  final rejected = response['account_state'] == 'rejected';
  await App.init();
  await App.localStorage.remove(rejected ? 'userId' : 'userProfileId');
  await AuthSession.save(response['token'].toString());
  await App.localStorage.setString(rejected ? 'userProfileId' : 'userId', id);
  curUserId = id;
  if (!context.mounted) return;

  UI.setSnackBar(response['message'].toString(), context, color: Colors.green);
  if (rejected) {
    // The driver can only correct the profile and send it again.
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => MyProfilePage()), (route) => false);
  } else {
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }
}

/// True when the login was refused because the account waits for approval;
/// this then shows the message for it.
bool showWaitForApproval(BuildContext context, Map response) {
  if (response['account_state'] != 'inactive' &&
      !response['message'].toString().contains('Approve')) {
    return false;
  }
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Alert'),
      content: const Text('Wait For Admin Approval'),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: MyColorName.primaryLite),
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('OK', style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
  return true;
}
