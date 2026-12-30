import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pristine_andaman_driver/Auth/Login/UI/LoginScreen.dart';
import 'package:pristine_andaman_driver/main.dart';
import 'package:pristine_andaman_driver/DrawerPages/Settings/language_cubit.dart';
import 'package:pristine_andaman_driver/DrawerPages/Settings/theme_cubit.dart';

void main() {
  testWidgets('the app opens and shows the login page', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MultiBlocProvider(providers: [
      BlocProvider(create: (context) => LanguageCubit('en')),
      BlocProvider(create: (context) => ThemeCubit(false)),
    ], child: WhyTaxiDriver()));
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
    // The start page waits, then a visitor without a login gets the login page
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
