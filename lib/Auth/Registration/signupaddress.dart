import 'dart:async';

import 'package:flutter/material.dart';

import '../../Api/CustomeButton.dart';
import '../../utils/colors.dart';
import '../../utils/places_service.dart';
import 'bankdetails.dart';
import 'signup_draft.dart';

class AddressSignUpScreen extends StatefulWidget {
  String? name;
  String? email;
  String? password;
  String? signupToken;
  String? mobile;
  String? contact;
  String? emergencycontact;
  String? emergencyemail;
  String? emergencyemailmain;
  String? gender;
  String? experience;
  String? adharf;
  String? adharb;
  String? profileimage;
  String? policeimage;
  String? licenseFrontImage;
  String? licenseBackImage;
  String? dob;
  String? edob;
  String? alcohal;
  String? licenseNo;
  final SignupDraft draft;

  AddressSignUpScreen(
      {Key,
      key,
      this.name,
      this.email,
      this.password,
      this.signupToken,
      this.mobile,
      this.contact,
      this.emergencycontact,
      this.emergencyemail,
      this.emergencyemailmain,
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
      this.alcohal,
      this.licenseNo,
      required this.draft});

  @override
  State<AddressSignUpScreen> createState() => _AddressSignUpScreenState();
}

class _AddressSignUpScreenState extends State<AddressSignUpScreen> {
  bool isLoading = false;
  final _formKey = GlobalKey<FormState>();
  bool _checked = false;
  late final statecontroller = widget.draft.state;
  late final pincodecontroller = widget.draft.pincode;
  late final citicontroller = widget.draft.city;
  late final addresscontroller = widget.draft.address;
  late final regioncontroller = widget.draft.region;
  var lat;
  var lang;

  // ── Address search ─────────────────────────────────────────────────────────
  final _places = PlacesService();
  final _searchKey = GlobalKey();
  late final _searchC = widget.draft.searchAddress;
  String _sessionToken = PlacesService.newSessionToken();
  Timer? _searchTimer;
  int _searchId = 0; // a reply with an older id is out of date
  bool _searching = false;
  String? _searchMessage;
  List<PlaceSuggestion> _suggestions = [];

  static const _searchFailed =
      'Address search is not available now. Please enter the address below.';

  @override
  void dispose() {
    _searchTimer?.cancel();
    _places.close();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    _searchTimer?.cancel();
    final input = text.trim();
    final id = ++_searchId;
    setState(() {
      _searchMessage = null;
      _searching = false;
      if (input.length < 3) _suggestions = [];
    });
    if (input.length < 3) return;
    _searchTimer =
        Timer(const Duration(milliseconds: 400), () => _search(input, id));
  }

  Future<void> _search(String input, int id) async {
    setState(() => _searching = true);
    List<PlaceSuggestion> found = [];
    String? message;
    try {
      found = await _places.search(input, _sessionToken);
      if (found.isEmpty)
        message = 'No matching address. Please enter the address below.';
    } catch (_) {
      message = _searchFailed;
    }
    if (!mounted || id != _searchId) return;
    setState(() {
      _searching = false;
      _suggestions = found;
      _searchMessage = message;
    });
    _showSearchAtTop();
  }

  Future<void> _selectSuggestion(PlaceSuggestion suggestion) async {
    closeKeyboard();
    final id = ++_searchId;
    final token = _sessionToken;
    _sessionToken = PlacesService.newSessionToken();
    setState(() {
      _searchC.text = suggestion.fullText;
      _suggestions = [];
      _searching = true;
    });
    PlaceAddress? found;
    try {
      found = await _places.details(suggestion.placeId, token);
    } catch (_) {}
    if (!mounted || id != _searchId) return;
    setState(() {
      _searching = false;
      if (found == null) {
        _searchMessage = _searchFailed;
        return;
      }
      widget.draft
        ..autoFill(addresscontroller, found.fullAddress)
        ..autoFill(statecontroller, found.state)
        ..autoFill(citicontroller, found.city)
        ..autoFill(pincodecontroller, found.pincode)
        ..autoFill(regioncontroller, found.district);
    });
  }

  void _clearSearch() {
    _searchC.clear();
    _onSearchChanged('');
  }

  /// Keeps the search field at the top so the keyboard leaves room for the
  /// suggestions under it.
  void _showSearchAtTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final search = _searchKey.currentContext;
      if (search != null)
        Scrollable.ensureVisible(search,
            duration: const Duration(milliseconds: 200));
    });
  }

  Widget _addressSearch() {
    return Column(
      key: _searchKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _searchC,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          decoration: _dec('Search Address', Icons.search, req: false).copyWith(
            suffixIcon: _searching
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: MyColorName.primaryLite),
                    ),
                  )
                : _searchC.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: _clearSearch,
                      ),
          ),
        ),
        if (_searchMessage != null)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 6),
            child: Text(_searchMessage!,
                style: const TextStyle(fontSize: 12, color: Color(0xFF5B5959))),
          ),
        if (_suggestions.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE0E0E0), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final suggestion in _suggestions)
                  InkWell(
                    onTap: () => _selectSuggestion(suggestion),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 9),
                      child: Row(
                        children: [
                          const Icon(Icons.place_outlined,
                              color: MyColorName.primaryLite, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(suggestion.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13)),
                                if (suggestion.subtitle.isNotEmpty)
                                  Text(suggestion.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF9E9E9E))),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Google asks for this where suggestions are shown without a map.
                const Padding(
                  padding: EdgeInsets.fromLTRB(14, 4, 14, 8),
                  child: Text('Powered by Google',
                      style: TextStyle(fontSize: 11, color: Color(0xFF5B5959))),
                ),
              ],
            ),
          ),
      ],
    );
  }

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
    return Scaffold(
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
                    _stepIndicator(1),
                    Row(
                      children: const [
                        Text(
                          'Address Details',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ── Search Address (optional) ─────────────────────────
                    _addressSearch(),
                    const SizedBox(height: 8),

                    // ── Current Address ───────────────────────────────────
                    TextFormField(
                      controller: addresscontroller,
                      maxLines: 1,
                      decoration: _dec('Current Address', Icons.location_on),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty)
                          return 'Please Enter Current Address';
                        if (value.trim().length < 3)
                          return 'Current Address must be at least 3 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),

                    // ── State ─────────────────────────────────────────────
                    TextFormField(
                      controller: statecontroller,
                      decoration: _dec('State', Icons.flag_outlined),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty)
                          return 'Please Enter State';
                        if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim()))
                          return 'State must contain only letters';
                        if (value.trim().length < 3)
                          return 'State name must be at least 3 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),

                    // ── City ──────────────────────────────────────────────
                    TextFormField(
                      textCapitalization: TextCapitalization.words,
                      controller: citicontroller,
                      decoration: _dec('City', Icons.location_city),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty)
                          return 'Please Enter City';
                        if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim()))
                          return 'City must contain only letters';
                        if (value.trim().length < 3)
                          return 'City name must be at least 3 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),

                    // ── Pin Code ──────────────────────────────────────────
                    TextFormField(
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      controller: pincodecontroller,
                      decoration: _dec('Pin Code', Icons.pin_drop),
                      validator: (value) {
                        if (value!.isEmpty) return 'Please Enter Pin Code';
                        if (value.length < 6)
                          return 'Pin Code must be exactly 6 digits';
                        if (!RegExp(r'^[0-9]+$').hasMatch(value))
                          return 'Pin Code must contain only digits';
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),

                    // ── Region ────────────────────────────────────────────
                    TextFormField(
                      controller: regioncontroller,
                      decoration: _dec('Region', Icons.terrain),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty)
                          return 'Please Enter Region';
                        if (value.trim().length < 3)
                          return 'Region must be at least 3 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 32),

                    // ── Next button ───────────────────────────────────────
                    InkWell(
                      onTap: () {
                        closeKeyboard();
                        setState(() => _checked = true);
                        if (validateSignupForm(_formKey)) {
                          setState(() => isLoading = true);
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => BankDetailsScr(
                                  name: widget.name.toString(),
                                  email: widget.email.toString(),
                                  password: widget.password,
                                  signupToken: widget.signupToken,
                                  mobile: widget.mobile.toString(),
                                  contact: widget.contact.toString(),
                                  emergencycontact:
                                      widget.emergencycontact.toString(),
                                  emergencyemail:
                                      widget.emergencyemail.toString(),
                                  emergencyemailmain:
                                      widget.emergencyemailmain.toString(),
                                  gender: widget.gender.toString(),
                                  experience: widget.experience.toString(),
                                  adharf: widget.adharf.toString(),
                                  adharb: widget.adharb.toString(),
                                  licenseFrontImage:
                                      widget.licenseFrontImage.toString(),
                                  profileimage: widget.profileimage.toString(),
                                  policeimage: widget.policeimage.toString(),
                                  alcohal: widget.alcohal.toString(),
                                  address: addresscontroller.text.toString(),
                                  state: statecontroller.text.toString(),
                                  city: citicontroller.text.toString(),
                                  pincode: pincodecontroller.text.toString(),
                                  region: regioncontroller.text.toString(),
                                  licenseBackImage: widget.licenseBackImage,
                                  dob: widget.dob,
                                  edob: widget.edob,
                                  licenseNo: widget.licenseNo,
                                  draft: widget.draft,
                                ),
                              ));
                          setState(() => isLoading = false);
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
                                  "Next",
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
    );
  }

  String _getAreaFromAddress(String formattedAddress) {
    List<String> addressComponents = formattedAddress.split(', ');
    String area = addressComponents.firstWhere(
      (element) => element.endsWith('Area'),
      orElse: () => 'N/A',
    );
    return area;
  }
}
