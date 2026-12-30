import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../Api/CustomeButton.dart';
import '../Theme/style.dart';
import '../utils/new_utils/loadingwidget.dart';
import 'package:pristine_andaman_driver/utils/Session.dart' show setSnackbar;
import 'package:pristine_andaman_driver/utils/constant.dart' show serverRoot;

class SupportScr extends StatefulWidget {
  const SupportScr({Key? key}) : super(key: key);

  @override
  State<SupportScr> createState() => _SupportScrState();
}

class _SupportScrState extends State<SupportScr> {
  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    getSupport();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        body: !isLoading
            ? Stack(
                children: [
                  customdecorationFORScr(context, "Customer Support"),
                  Container(
                    margin: EdgeInsets.only(
                        top: MediaQuery.of(context).size.height * 0.13),
                    height: MediaQuery.of(context).size.height,
                    width: MediaQuery.of(context).size.width,
                    decoration: const BoxDecoration(
                      color: Color(0xffF6F6F6),
                      borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(30),
                          topRight: Radius.circular(30)),
                    ),
                    child: SingleChildScrollView(
                      child: Padding(
                        padding:
                            const EdgeInsets.only(left: 20, right: 20, top: 20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.support_agent,
                              size: 120,
                              color: AppTheme.secondaryColor,
                            ),
                            SizedBox(
                              height: 20,
                            ),
                            Center(
                              child: Text(
                                'How Can We Help You?',
                                style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.secondaryColor),
                              ),
                            ),
                            SizedBox(
                              height: 10,
                            ),
                            Center(
                              child: Text(
                                'Call or email us, our support team will help you.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 15,
                                    color: AppTheme.secondaryColor),
                              ),
                            ),
                            SizedBox(
                              height: 10,
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.support_agent,
                                  size: 20,
                                  color: AppTheme.secondaryColor,
                                ),
                                SizedBox(
                                  width: 5,
                                ),
                                InkWell(
                                  onTap: () {
                                    if (mobilee == null) return;
                                    _open("tel:${mobilee.toString()}");
                                  },
                                  child: Text(
                                    '${mobilee ?? "Not available"}',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w400,
                                        color: AppTheme.secondaryColor),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(
                              height: 5,
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.email,
                                  size: 20,
                                  color: AppTheme.secondaryColor,
                                ),
                                SizedBox(
                                  width: 5,
                                ),
                                Flexible(
                                    child: InkWell(
                                  onTap: () {
                                    if (emaill == null) return;
                                    _open(Uri(
                                            scheme: 'mailto',
                                            path: emaill.toString())
                                        .toString());
                                  },
                                  child: Text(
                                    '${emaill ?? ""}',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w400,
                                        color: AppTheme.secondaryColor),
                                  ),
                                )),
                              ],
                            ),
                            SizedBox(
                              height: 20,
                            ),
                            SizedBox(
                              height: 30,
                            )
                          ],
                        ),
                      ),
                    ),
                  )
                ],
              )
            : Container(
                height: MediaQuery.of(context).size.height / 2,
                child: Center(child: LoadingWidget2(context))),
      ),
    );
  }

  bool isLoading = false;
  var emaill;
  var mobilee;

  Future<void> getSupport() async {
    setState(() {
      isLoading = true;
    });

    var headers = {
      'Cookie': 'ci_session=6c0fcaf4599389035573c1a4171e5a8fb5c97331'
    };
    var request = http.MultipartRequest('POST',
        Uri.parse('${serverRoot}api/Authentication/apiCustomerSupport'));

    request.headers.addAll(headers);

    try {
      http.StreamedResponse response =
          await request.send().timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      var result = await response.stream.bytesToString();
      var finalresult = jsonDecode(result);

        if (finalresult['status'] == true) {
          setState(() {
            final data = finalresult['data'];
            final phone = data['driver_number']?.toString() ?? '';
            mobilee = phone.isNotEmpty ? phone : data['user_number'];
            emaill = data['email'];
          });
        }
      } else {
        setSnackbar("Something Went Wrong", context);
      }
    } catch (_) {
      setSnackbar("Something Went Wrong", context);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _open(String url) async {
    try {
      if (await launch(url)) return;
    } catch (_) {}
    setSnackbar("Unable to open. Please try again.", context);
  }
}
