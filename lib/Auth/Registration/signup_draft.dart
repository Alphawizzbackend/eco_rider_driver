import 'package:flutter/material.dart';

/// What the three signup steps share: the entered details of steps 2 and 3,
/// form checking and the back button.
///
/// The first step owns the draft and stays open under the other two, so the
/// details survive going back and forth. They are kept in memory only: they
/// include bank details, so never write them to storage.
class SignupDraft {
  // Step 2
  final searchAddress = TextEditingController();
  final address = TextEditingController();
  final state = TextEditingController();
  final city = TextEditingController();
  final pincode = TextEditingController();
  final region = TextEditingController();

  /// The last value the address search put in each field.
  final Map<TextEditingController, String> _autoFilled = {};

  // Step 3
  final bankName = TextEditingController();
  final accountNumber = TextEditingController();
  final ifsc = TextEditingController();
  final upiId = TextEditingController();
  final referralCode = TextEditingController();

  /// Puts a value found by the address search in [field]. Without a value, an
  /// earlier search result is removed, but text the driver typed is kept.
  void autoFill(TextEditingController field, String value) {
    if (value.isNotEmpty) {
      field.text = value;
      _autoFilled[field] = value;
    } else if (field.text == _autoFilled.remove(field)) {
      field.clear();
    }
  }
}

/// Licence number as sent to the server: "MP09 2011-0012345" becomes
/// "MP0920110012345".
String normalizeLicenceNumber(String value) =>
    value.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

/// Closes the keyboard and forgets the field, so that the keyboard does not
/// open again on the way back to this step.
void closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

/// Checks every field, shows each error and scrolls to the topmost one.
bool validateSignupForm(GlobalKey<FormState> formKey) {
  final invalid = formKey.currentState!.validateGranularly();
  if (invalid.isEmpty) return true;

  double top(FormFieldState field) =>
      (field.context.findRenderObject() as RenderBox)
          .localToGlobal(Offset.zero)
          .dy;
  final first = invalid.reduce((a, b) => top(a) <= top(b) ? a : b);
  Scrollable.ensureVisible(first.context,
      alignment: 0.05, duration: const Duration(milliseconds: 300));
  return false;
}

/// Gives a part of the form that is not a text field, such as a photo or a
/// choice, its own error. [isMissing] must read the current state.
class SignupRequired extends StatelessWidget {
  final bool Function() isMissing;
  final String message;
  final Widget Function(bool hasError) builder;

  const SignupRequired(
      {Key? key,
      required this.isMissing,
      required this.message,
      required this.builder})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return FormField<void>(
      validator: (_) => isMissing() ? message : null,
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          builder(field.hasError),
          if (field.hasError)
            Padding(
              padding: const EdgeInsets.only(left: 16, top: 6),
              child: Text(
                field.errorText!,
                // Same style as the errors under the text fields.
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

/// Back arrow over the signup header. Does the same as the phone's back button.
class SignupBackButton extends StatelessWidget {
  const SignupBackButton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 4,
      child: SafeArea(
        child: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
    );
  }
}
