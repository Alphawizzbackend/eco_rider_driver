import 'package:flutter/cupertino.dart';
import 'package:pristine_andaman_driver/utils/new_utils/ui.dart';

/// Payment for the plan screen, which no menu opens. It created its order with
/// a key inside the app, so it stays off until the server creates that order.
class RazorPayHelper {
  String amount;
  BuildContext context;
  ValueChanged onResult;
  RazorPayHelper(this.amount, this.context, this.onResult);

  init() {
    onResult("error");
    UI.setSnackBar("Online payment is not available", context);
  }
}
