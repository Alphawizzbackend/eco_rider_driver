import 'dart:convert';

import 'package:animation_wrappers/animation_wrappers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:pristine_andaman_driver/utils/colors.dart';
import 'package:pristine_andaman_driver/DrawerPages/Settings/rules.dart';
import 'package:pristine_andaman_driver/Locale/strings_enum.dart';
import 'package:pristine_andaman_driver/utils/Session.dart';
import 'package:pristine_andaman_driver/utils/constant.dart';
import 'package:pristine_andaman_driver/utils/widget.dart';
import 'package:http/http.dart' as http;

class FAQs {
  final Strings title;
  final Strings subtitle;

  FAQs(this.title, this.subtitle);
}

class FaqPage extends StatefulWidget {
  @override
  _FaqPageState createState() => _FaqPageState();
}

class _FaqPageState extends State<FaqPage> {
  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  @override
  void initState() {
    super.initState();
    getFaq();
  }

  bool loading = true;
  List<RuleModel> ruleList = [];
  bool _failed = false;

  getFaq() async {
    setState(() {
      loading = true;
      _failed = false;
    });
    try {
      final res = await http
          .get(Uri.parse(baseUrl + "needhelpdriver"))
          .timeout(const Duration(seconds: 30));
      final Map response = jsonDecode(res.body);
      if (res.statusCode != 200) throw const FormatException();
      final rows = response['status'] == true ? response['need_help'] : [];
      ruleList = [
        for (var v in rows)
          RuleModel(v['id'].toString(), (v['title'] ?? '').toString(),
              (v['description'] ?? '').toString())
      ];
    } catch (_) {
      _failed = true;
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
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
          'FAQs',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      // drawer: AppDrawer(false),
      body: FadedSlideAnimation(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Text(
                  getTranslated(context, Strings.READ_FAQS)!,
                  style: theme.textTheme.bodyMedium!
                      .copyWith(color: theme.hintColor),
                ),
              ),
              SizedBox(height: 20),
              ruleList.length > 0
                  ? Container(
                      color: theme.colorScheme.background,
                      padding: EdgeInsets.only(top: 16),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: ruleList.length,
                        physics: NeverScrollableScrollPhysics(),
                        itemBuilder: (context, index) => Container(
                          decoration:
                              boxDecoration(radius: 10, showShadow: true),
                          margin: EdgeInsets.all(getWidth(10)),
                          child: Material(
                            type: MaterialType.transparency,
                            child: ExpansionTile(
                            tilePadding: EdgeInsets.symmetric(
                                horizontal: 20, vertical: 4),
                            title: Text(
                              ruleList[index].title.trim(),
                              style: theme.textTheme.titleLarge,
                            ),
                            children: [
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 10),
                                child: faqAnswer(ruleList[index].description),
                              )
                            ],
                            expandedAlignment: Alignment.centerLeft,
                            trailing: Icon(
                              Icons.keyboard_arrow_down,
                              color: theme.primaryColor,
                              size: 20,
                            ),
                          )),
                        ),
                      ),
                    )
                  : Center(
                      child: loading
                          ? CircularProgressIndicator()
                          : _failed
                              ? Column(
                                  children: [
                                    Text("The questions could not be loaded."),
                                    TextButton(
                                        onPressed: getFaq,
                                        child: Text("Try Again")),
                                  ],
                                )
                              : Text("No FAQs available"),
                    )
            ],
          ),
        ),
        beginOffset: Offset(0, 0.3),
        endOffset: Offset(0, 0),
        slideCurve: Curves.linearToEaseOut,
      ),
    );
  }
}

final _markup = RegExp(r'<[a-zA-Z/][^>]*>|&[a-zA-Z#0-9]+;');

/// Answers are plain text; some older ones contain HTML. Neither shows tags,
/// and the line breaks of the plain ones stay.
Widget faqAnswer(String answer) {
  final text = answer.trim();
  return _markup.hasMatch(text) ? Html(data: text) : Text(text);
}
