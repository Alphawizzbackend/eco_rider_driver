// The app is also built without google-services.json. Then there are no push
// messages, but nothing may wait for them.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pristine_andaman_driver/Auth/auth_widgets.dart';
import 'package:pristine_andaman_driver/utils/PushNotificationService.dart';

void main() {
  testWidgets('without the Firebase setup the app goes on without messages',
      (t) async {
    late PushNotificationService service;
    await t.pumpWidget(Builder(builder: (context) {
      service = PushNotificationService(context: context, onResult: (_) {});
      return const SizedBox();
    }));
    await service.initialise();
    await service.permissionAnswered; // The question for the location waits for it.
    expect(await currentFcmToken(), ''); // The login does not need the token.
  });
}
