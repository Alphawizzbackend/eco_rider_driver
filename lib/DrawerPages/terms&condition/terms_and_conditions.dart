import 'package:flutter/material.dart';
import 'package:pristine_andaman_driver/Theme/style.dart';
import 'package:html/parser.dart';

import '../../utils/ApiBaseHelper.dart';
import '../../utils/colors.dart';
import '../../utils/constant.dart';
import '../../utils/new_utils/ui.dart';

class TermsAndConditions extends StatefulWidget {
  const TermsAndConditions();

  @override
  State<TermsAndConditions> createState() => _TermsAndConditionsState();
}

class _TermsAndConditionsState extends State<TermsAndConditions> {
  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    getData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: InkWell(
          onTap: () => Navigator.pop(context),
          child: Icon(
            Icons.arrow_back_ios,
            size: 20,
            color: Colors.white,
          ),
        ),
        backgroundColor: MyColorName.primaryLite,
        title: Text(
          'Terms & Conditions',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: status
              ? Center(child: CircularProgressIndicator())
              : Column(
                  children: [Text(data?.body?.text ?? "Content not available")],
                ),
        ),
      ),
    );
  }

  ApiBaseHelper apiBase = new ApiBaseHelper();
  bool isNetwork = false;
  bool status = false;
  var data;
  getData() async {
    status = true;
    setState(() {});
    try {
      Map response = await apiBase.getAPICall(
        Uri.parse(baseUrl1 + "payment/page/driver-terms-nd-conditions"),
      );
      if (response['status'] == true) {
        final value = response["data"]?['value']?.toString() ?? '';
        if (value.isNotEmpty && value != '0') data = parse(value);
      } else {
        UI.setSnackBar(
            (response['message'] ?? "Something Went Wrong").toString(),
            context);
      }
    } catch (_) {
      UI.setSnackBar("Something Went Wrong", context);
    }
    status = false;
    setState(() {});
  }
}
