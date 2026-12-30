import 'package:flutter/material.dart';
import 'package:pristine_andaman_driver/utils/PushNotificationService.dart';
import '../../login_navigator.dart';
import 'login_interactor.dart';
import 'LoginScreen.dart';

class LoginPage extends StatefulWidget {
  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> implements LoginInteractor {
  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    PushNotificationService notificationService = new PushNotificationService(context: context,onResult: (result){

    });
    notificationService.initialise();
  }

  @override
  Widget build(BuildContext context) {
    return LoginScreen();
  }

  @override
  void loginWithMobile(String isoCode, String mobileNumber) {
    Navigator.pushNamed(context, LoginRoutes.registration,
        arguments: isoCode + mobileNumber);
  }
}
