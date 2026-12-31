import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pristine_andaman_driver/Theme/style.dart';
import 'package:pristine_andaman_driver/utils/ApiBaseHelper.dart';
import 'package:pristine_andaman_driver/utils/Session.dart';
import 'package:pristine_andaman_driver/utils/colors.dart';
import 'package:pristine_andaman_driver/utils/constant.dart';
import 'package:pristine_andaman_driver/utils/widget.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:pristine_andaman_driver/utils/validators.dart';

class WalletPage extends StatefulWidget {
  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ApiBaseHelper apiBase = ApiBaseHelper();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _bankNameController = TextEditingController();
  final TextEditingController _accountNumberController = TextEditingController();
  final TextEditingController _bankCodeController = TextEditingController();
  final TextEditingController _withdrawAmountController = TextEditingController();
  Razorpay? _razorpay;

  int _walletAction = 0;
  double totalBal = 0;
  double minimumBal = 0;
  bool saveStatus = false;
  bool loading = false;
  bool withdrawLoading = false;
  bool historyLoading = false;

  List<Map<String, dynamic>> historyList = [];
  List<WithdrawModel> withdrawList = [];

  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _initRazorpay();
    _bankNameController.text = Validators.clean(bankName);
    _accountNumberController.text = Validators.clean(accountNumber);
    _bankCodeController.text = Validators.clean(code);
    _loadAll();
  }

  Future<void> _loadAll() async {
    fetchHistory();
    await Future.wait([getSetting(), getWallet(), getWithdraw()]);
    setState(() => saveStatus = true);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _razorpay?.clear();
    _amountController.dispose();
    _bankNameController.dispose();
    _accountNumberController.dispose();
    _bankCodeController.dispose();
    _withdrawAmountController.dispose();
    super.dispose();
  }

  void _initRazorpay() {
    _razorpay = Razorpay();
    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  Future<void> getSetting() async {
    try {
      Map params = {"user_id": curUserId.toString()};
      Map response = await apiBase.postAPICall(
          Uri.parse(baseUrl1 + "Authentication/minimum_balance"), params);
      if (response['status']) {
        var data = response["data"][0];
        minimumBal =
            double.tryParse(data['wallet_amount']?.toString() ?? '') ?? 0;
      } else {
        setSnackbar(response['message'], context);
      }
    } on TimeoutException catch (_) {
      setSnackbar("Something Went Wrong", context);
    }
  }

  Future<void> getWallet() async {
    try {
      // The stored balance, also for a driver without transactions.
      Map response = await apiBase.getAPICall(
          Uri.parse(baseUrl1 + "WalletV2/balance?driver_id=$curUserId"));
      if (response['status'] == true) {
        setState(() {
          totalBal =
              double.tryParse(response['data']['balance'].toString()) ?? 0;
        });
      } else {
        setSnackbar(response['message'], context);
      }
    } on TimeoutException catch (_) {
      setSnackbar("Something Went Wrong", context);
    }
  }

  Future<void> getWithdraw() async {
    try {
      Map params = {"driver_id": curUserId.toString()};
      Map response = await apiBase.postAPICall(
          Uri.parse(baseUrl1 + "Authentication/get_widrwwal"), params);
      if (response['status']) {
        var data = response["data"];
        setState(() {
          withdrawList = [
            for (var v in data)
              WithdrawModel(v['id'].toString(), v['amount'].toString(),
                  v['status'].toString(), v['added_date'].toString())
          ];
        });
      } else if (response['network_error'] == true) {
        setSnackbar(response['message'], context);
      }
    } on TimeoutException catch (_) {
      setSnackbar("Something Went Wrong", context);
    }
  }

  Future<void> fetchHistory() async {
    if (curUserId == null) return;
    setState(() => historyLoading = true);
    try {
      final response = await http
          .get(
            Uri.parse(
                '${serverRoot}api/driver/WalletV2/history?driver_id=$curUserId'),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final bool status = decoded['status'] == true ||
              decoded['status'] == 1 ||
              decoded['status'].toString() == '1' ||
              decoded['status'].toString().toLowerCase() == 'true';

          if (status) {
            final dataList = decoded['data'];
            if (dataList is List) {
              final list = List<Map<String, dynamic>>.from(
                  dataList.map((e) => Map<String, dynamic>.from(e)));
              setState(() {
                historyList = list;
              });
            }
          }
        }
      }
    } on TimeoutException {
      _showSnack("Request timed out. Please try again.");
    } catch (e) {}
    setState(() => historyLoading = false);
  }

  Future<void> _refreshAll() async {
    await Future.wait([getWallet(), getWithdraw(), fetchHistory()]);
  }

  Future<void> submitWithdraw() async {
    if (withdrawLoading) return;
    FocusScope.of(context).unfocus();
    // The server pays to the bank account of the profile.
    if (_bankNameController.text.isEmpty ||
        _accountNumberController.text.isEmpty) {
      _showSnack("Please add your bank details in your profile first");
      return;
    }

    final double maxWithdraw = totalBal - minimumBal;
    if (maxWithdraw < 1) {
      _showSnack("You have no balance available to withdraw");
      return;
    }
    final wrong = Validators.amount(_withdrawAmountController.text,
        max: maxWithdraw,
        tooMuch: "You can withdraw only \u{20B9}${maxWithdraw.floor()}");
    if (wrong != null) {
      _showSnack(wrong);
      return;
    }

    final String amount = _withdrawAmountController.text.trim();
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Withdraw money?"),
        content: Text("\u{20B9}$amount will be sent to\n"
            "${_bankNameController.text}\n"
            "Account ${_accountNumberController.text}\n\n"
            "You cannot take the request back."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Cancel")),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Withdraw")),
        ],
      ),
    );
    if (yes != true || !mounted || withdrawLoading) return;

    try {
      setState(() => withdrawLoading = true);
      Map params = {
        "driver_id": curUserId.toString(),
        "amount": amount,
      };
      Map response = await apiBase.postAPICall(
          Uri.parse(baseUrl1 + "Authentication/send_windraw_request"), params);
      setState(() => withdrawLoading = false);
      if (response['status']) {
        _showSnack(response['message'] ?? 'Withdrawal request submitted');
        _withdrawAmountController.clear();
        _refreshAll();
      } else {
        _showSnack(response['message'] ?? 'Withdrawal failed');
        _refreshAll();
      }
    } on TimeoutException catch (_) {
      setState(() => withdrawLoading = false);
      _showSnack("Something Went Wrong");
    }
  }

  /// The order that the server created for the running payment.
  Map<String, dynamic> _order = {};

  /// A finished payment that the server has not confirmed yet.
  PaymentSuccessResponse? _unconfirmed;

  Future<void> _createRazorpayOrder() async {
    if (loading) return;
    if (_unconfirmed != null) {
      // Already paid: only the confirmation is repeated, not the payment.
      setState(() => loading = true);
      _handlePaymentSuccess(_unconfirmed!);
      return;
    }
    final amountText = _amountController.text.trim();
    final wrong = Validators.amount(amountText, max: 50000);
    if (wrong != null) {
      _showSnack(wrong);
      return;
    }

    setState(() => loading = true);

    try {
      final res = await http.post(
        Uri.parse('${serverRoot}api/driver/WalletV2/create_order'),
        body: {'driver_id': curUserId ?? '', 'amount': amountText},
      ).timeout(const Duration(seconds: 30));
      final reply = jsonDecode(res.body);
      if (reply['status'] == true) {
        _order = Map<String, dynamic>.from(reply['data']);
        _openCheckout();
      } else {
        setState(() => loading = false);
        _showSnack(reply['message'] ??
            "Failed to create payment order. Please try again.");
      }
    } on TimeoutException {
      setState(() => loading = false);
      _showSnack("Request timed out. Please try again.");
    } catch (e) {
      setState(() => loading = false);
      _showSnack("Something went wrong. Please try again.");
    }
  }

  void _openCheckout() {
    final options = {
      'key': _order['key_id'],
      'amount': _order['amount_paise'],
      'name': 'EcoRider Driver',
      'order_id': _order['order_id'],
      'description': 'Add Money to Wallet',
      'external': {
        'wallets': ['paytm'],
      },
      'prefill': {
        'name': name,
        'contact': mobile,
        'email': email,
      },
      'notify': {'sms': true, 'email': true},
      'reminder_enable': true,
    };
    try {
      _razorpay!.open(options);
    } catch (e) {
      setState(() => loading = false);
      _showSnack("Something went wrong. Please try again.");
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    _unconfirmed = response;
    _capturePayment(
      paymentId: response.paymentId ?? '',
      signature: response.signature ?? '',
      paymentStatus: 'success',
      errorMessage: '',
      errorCode: '',
    );
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    _capturePayment(
      paymentId: '',
      paymentStatus: 'failed',
      errorMessage: response.message ?? '',
      errorCode: response.code?.toString() ?? '',
    );
    _showSnack("Payment cancelled or failed.");
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    setState(() => loading = false);
  }

  Future<void> _capturePayment({
    required String paymentId,
    String signature = '',
    required String paymentStatus,
    required String errorMessage,
    required String errorCode,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${serverRoot}api/driver/WalletV2/capture_payment'),
      );
      request.fields.addAll({
        'driver_id': curUserId ?? '',
        'amount': '${(_order['amount_paise'] ?? 0) / 100}',
        'order_id': '${_order['order_id'] ?? ''}',
        'signature': signature,
        'payment_status': paymentStatus,
        'payment_id': paymentId,
        'error_message': errorMessage,
        'error_code': errorCode,
      });

      final streamedResponse =
          await request.send().timeout(const Duration(seconds: 30));
      final responseBody = await streamedResponse.stream.bytesToString();

      setState(() => loading = false);

      if (streamedResponse.statusCode == 200) {
        final decoded = jsonDecode(responseBody);
        if (paymentStatus == 'success') {
          if (decoded['error_code'] != 'PAYMENT_PENDING') _unconfirmed = null;
          _showSnack(decoded['message'] ?? 'Amount added successfully!');
          if (decoded['status'] == true) _amountController.clear();
          _refreshAll();
        }
      } else if (paymentStatus == 'success') {
        _showNotConfirmed();
      }
    } on TimeoutException {
      setState(() => loading = false);
      if (paymentStatus == 'success') {
        _showNotConfirmed();
      }
    } catch (e) {
      setState(() => loading = false);
      if (paymentStatus == 'success') {
        _showNotConfirmed();
      }
    }
  }

  void _showNotConfirmed() {
    _showSnack("Your payment is not confirmed yet. Please tap the button "
        "again. You will not be charged twice.");
    _refreshAll();
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<bool> onWill() {
    Navigator.pop(context, true);
    return Future.value(false);
  }

  bool _hasValidAmount(String? amount) {
    if (amount == null) return false;
    final value = amount.trim().toLowerCase();
    return value.isNotEmpty && value != 'null';
  }

  String _withdrawAmountText(WithdrawModel item) {
    if (!_hasValidAmount(item.amount)) return '\u{20B9}0';
    return '-\u{20B9}${item.amount}';
  }

  String _formatDate(dynamic dateVal) {
    if (dateVal == null) return '';
    try {
      final dt = DateTime.parse(dateVal.toString());
      return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
    } catch (_) {
      return dateVal.toString();
    }
  }

  bool _isCredit(Map<String, dynamic> item) {
    final crDr = (item['cr_dr'] ?? '').toString().toLowerCase().trim();
    if (crDr == '+1' || crDr == 'cr' || crDr == 'credit') return true;
    if (crDr == '-1' || crDr == 'dr' || crDr == 'debit') return false;
    final sign = (item['sign'] ?? '').toString().trim();
    if (sign == '+') return true;
    if (sign == '-') return false;
    final mode = (item['payment_mode'] ?? '').toString().toLowerCase();
    if (mode == 'razorpay') return true;
    // Older rows have no direction, only a note.
    final note = (item['Note'] ?? '').toString().toLowerCase();
    return note.contains('bonus') ||
        note.contains('disapproved') ||
        note.contains('complete ride') ||
        note.contains('extra amount') ||
        note.contains('credited');
  }

  Widget _buildBalanceCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryColor,
            AppTheme.primaryColor.withOpacity(0.85),
            MyColorName.primaryDark,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.account_balance_wallet_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  getTranslated(context, "AVAILABLE_AMOUNT") ??
                      "Available Balance",
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '\u{20B9}${totalBal.toStringAsFixed(2)}',
                    style: theme.textTheme.headlineMedium!.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 28,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required Widget child,
    EdgeInsetsGeometry margin = const EdgeInsets.symmetric(horizontal: 16),
  }) {
    return Container(
      width: double.infinity,
      margin: margin,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String message,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scrollableTabContent({
    required Future<void> Function() onRefresh,
    required Widget child,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return RefreshIndicator(
          onRefresh: onRefresh,
          color: AppTheme.primaryColor,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: child,
            ),
          ),
        );
      },
    );
  }

  InputDecoration _fieldDecoration(String label, {IconData? prefixIcon}) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.grey.shade600),
      floatingLabelStyle: TextStyle(
        color: AppTheme.primaryColor,
        fontWeight: FontWeight.w600,
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: AppTheme.primaryColor)
          : null,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppTheme.primaryColor, width: 1.5),
      ),
    );
  }

  Widget _buildWalletActionToggle(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildWalletToggleButton(
              theme: theme,
              index: 0,
              icon: Icons.add_card_rounded,
              label: getTranslated(context, "Addmoney") ?? "Add Money",
            ),
          ),
          Expanded(
            child: _buildWalletToggleButton(
              theme: theme,
              index: 1,
              icon: Icons.account_balance_outlined,
              label: getTranslated(context, "Withdrawmoney") ?? "Withdraw",
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWalletToggleButton({
    required ThemeData theme,
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool selected = _walletAction == index;
    return GestureDetector(
      onTap: () => setState(() => _walletAction = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? AppTheme.primaryColor : Colors.grey.shade600,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppTheme.primaryColor : Colors.grey.shade600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddMoneyFields(ThemeData theme) {
    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            getTranslated(context, "Addmoney") ?? "Add Money to Wallet",
            style: theme.textTheme.titleMedium!.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountController,
            cursorColor: AppTheme.primaryColor,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            keyboardType: TextInputType.number,
            inputFormatters: Validators.digits(9),
            decoration: _fieldDecoration(
              getTranslated(context, "Enteramonut") ?? "Enter Amount",
              prefixIcon: Icons.currency_rupee,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: loading ? null : _createRazorpayOrder,
              icon: loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.payment_rounded, color: Colors.white),
              label: Text(
                getTranslated(context, "Addmoney") ?? "Add Money",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                disabledBackgroundColor:
                    AppTheme.primaryColor.withOpacity(0.6),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWithdrawFields(ThemeData theme) {
    final double maxWithdraw =
        (totalBal - minimumBal).clamp(0, double.infinity);
    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            getTranslated(context, "Withdrawmoney") ?? "Withdraw Money",
            style: theme.textTheme.titleMedium!.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Available to withdraw: \u{20B9}${maxWithdraw.floor()}",
            style: theme.textTheme.bodySmall!.copyWith(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _bankNameController,
            readOnly: true,
            cursorColor: AppTheme.primaryColor,
            style: const TextStyle(fontSize: 15),
            decoration: _fieldDecoration(
              getTranslated(context, "BANK_NAME") ?? "Bank Name",
              prefixIcon: Icons.account_balance,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _accountNumberController,
            readOnly: true,
            cursorColor: AppTheme.primaryColor,
            style: const TextStyle(fontSize: 15),
            decoration: _fieldDecoration(
              getTranslated(context, "ACC_NUM") ?? "Account Number",
              prefixIcon: Icons.numbers_rounded,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bankCodeController,
            readOnly: true,
            cursorColor: AppTheme.primaryColor,
            style: const TextStyle(fontSize: 15),
            decoration: _fieldDecoration(
              getTranslated(context, "BANK_CODE") ?? "IFSC Code",
              prefixIcon: Icons.code_rounded,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _withdrawAmountController,
            cursorColor: AppTheme.primaryColor,
            style: const TextStyle(fontSize: 15),
            keyboardType: TextInputType.number,
            inputFormatters: Validators.digits(9),
            decoration: _fieldDecoration(
              getTranslated(context, "ENTER_AMOUNT_TO_TRANSFER") ??
                  "Enter Withdraw Amount",
              prefixIcon: Icons.currency_rupee,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: withdrawLoading ? null : submitWithdraw,
              icon: withdrawLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.send_rounded, color: Colors.white),
              label: Text(
                getTranslated(context, "SUBMIT") ?? "Submit",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: MyColorName.primaryDark,
                disabledBackgroundColor:
                    MyColorName.primaryDark.withOpacity(0.6),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWalletTab(ThemeData theme) {
    return _scrollableTabContent(
      onRefresh: _refreshAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildWalletActionToggle(theme),
          _walletAction == 0
              ? _buildAddMoneyFields(theme)
              : _buildWithdrawFields(theme),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildTxnCard({
    required ThemeData theme,
    required bool credit,
    required String title,
    required String? dateText,
    required String amountText,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (dateText != null && dateText.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    dateText,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amountText,
            style: TextStyle(
              color: iconColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsTab(ThemeData theme) {
    if (historyLoading && historyList.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (historyList.isEmpty) {
      return _scrollableTabContent(
        onRefresh: fetchHistory,
        child: _buildEmptyState(
          icon: Icons.receipt_long_outlined,
          message: getTranslated(context, "Notransaction") ??
              "No transactions found",
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: fetchHistory,
      color: AppTheme.primaryColor,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        itemCount: historyList.length,
        itemBuilder: (context, index) {
          final item = historyList[index];
          final bool credit = _isCredit(item);
          final String amountDisplay = (item['txn_amount'] != null &&
                  item['txn_amount'].toString().trim().isNotEmpty)
              ? item['txn_amount'].toString()
              : (item['balance'] != null
                  ? item['balance'].toString()
                  : '0');
          final String noteVal =
              (item['Note'] ?? item['note'] ?? '').toString().trim();
          final String title = noteVal.isNotEmpty
              ? noteVal
              : (item['description'] ?? '').toString().trim().isNotEmpty
                  ? item['description'].toString().trim()
                  : 'Txn ID: ${item['txn_id'] ?? item['wallet_id'] ?? '-'}';
          final dynamic dateVal =
              item['txn_date'] ?? item['date_modified'] ?? item['date_added'];
          return _buildTxnCard(
            theme: theme,
            credit: credit,
            title: title,
            dateText: dateVal != null ? _formatDate(dateVal) : null,
            amountText:
                '${credit ? '+' : '-'}\u{20B9}${amountDisplay.replaceFirst('-', '')}',
            icon: credit
                ? Icons.arrow_downward_rounded
                : Icons.arrow_upward_rounded,
            iconColor: credit ? Colors.green.shade700 : Colors.red.shade700,
            iconBg: credit ? Colors.green.shade50 : Colors.red.shade50,
          );
        },
      ),
    );
  }

  Color _withdrawStatusColor(String status) {
    if (status == "1") return Colors.green.shade700;
    if (status == "0") return Colors.orange.shade700;
    return Colors.red.shade700;
  }

  String _withdrawStatusLabel(String status) {
    if (status == "1") return "Confirmed";
    if (status == "0") return "Pending";
    return "Cancelled";
  }

  IconData _withdrawStatusIcon(String status) {
    if (status == "1") return Icons.check_circle_outline;
    if (status == "0") return Icons.hourglass_top_rounded;
    return Icons.cancel_outlined;
  }

  Widget _buildWithdrawalTab(ThemeData theme) {
    if (!saveStatus) {
      return const Center(child: CircularProgressIndicator());
    }
    if (withdrawList.isEmpty) {
      return _scrollableTabContent(
        onRefresh: getWithdraw,
        child: _buildEmptyState(
          icon: Icons.account_balance_outlined,
          message: "No withdrawal requests yet",
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: getWithdraw,
      color: AppTheme.primaryColor,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        itemCount: withdrawList.length,
        itemBuilder: (context, index) {
          final item = withdrawList[index];
          final statusColor = _withdrawStatusColor(item.status);
          final amountText = _withdrawAmountText(item);
          final amountColor = item.status == "1"
              ? Colors.red.shade700
              : item.status == "0"
                  ? Colors.orange.shade700
                  : Colors.grey.shade600;
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade100),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _withdrawStatusIcon(item.status),
                    color: statusColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _withdrawStatusLabel(item.status),
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        getDate(item.added_date),
                        style: theme.textTheme.bodySmall!.copyWith(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      amountText,
                      style: TextStyle(
                        color: amountColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    if (item.status == "0") ...[
                      const SizedBox(height: 2),
                      Text(
                        "Pending",
                        style: TextStyle(
                          color: Colors.orange.shade600,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTab(IconData icon, String label) {
    return Tab(
      height: 56,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return WillPopScope(
      onWillPop: onWill,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6F8),
        appBar: AppBar(
          centerTitle: true,
          elevation: 0,
          title: Text(
            getTranslated(context, "WALLET") ?? "Wallet",
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 17,
            ),
          ),
          backgroundColor: AppTheme.primaryColor,
          leading: IconButton(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
        ),
        body: saveStatus
            ? Column(
                children: [
                  _buildBalanceCard(theme),
                  Material(
                    color: Colors.white,
                    child: TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      tabAlignment: TabAlignment.center,
                      indicatorColor: AppTheme.primaryColor,
                      indicatorWeight: 3,
                      labelColor: AppTheme.primaryColor,
                      unselectedLabelColor: Colors.grey.shade500,
                      dividerColor: Colors.grey.shade200,
                      labelPadding:
                          const EdgeInsets.symmetric(horizontal: 20),
                      tabs: [
                        _buildTab(Icons.account_balance_wallet_outlined,
                            getTranslated(context, "WALLET") ?? "Wallet"),
                        _buildTab(Icons.history_rounded,
                            getTranslated(context, "RECENT_TRANS") ?? "History"),
                        _buildTab(Icons.account_balance_outlined,
                            getTranslated(context, "Withdrawhistory") ??
                                "Withdraw"),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildWalletTab(theme),
                        _buildTransactionsTab(theme),
                        _buildWithdrawalTab(theme),
                      ],
                    ),
                  ),
                ],
              )
            : const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class WithdrawModel {
  String id, amount, status, added_date;
  WithdrawModel(this.id, this.amount, this.status, this.added_date);
}
