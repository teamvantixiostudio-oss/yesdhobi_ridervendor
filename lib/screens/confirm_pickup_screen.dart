import 'dart:async';
import 'package:flutter/material.dart';
import 'package:yesdhobi_ridervendor/theme.dart';
import 'package:yesdhobi_ridervendor/models/order_flow_model.dart';
import 'package:yesdhobi_ridervendor/widgets/custom_back_button.dart';
import 'package:yesdhobi_ridervendor/widgets/otp_input.dart';
import 'package:yesdhobi_ridervendor/widgets/app_bottom_nav.dart';
import 'package:yesdhobi_ridervendor/screens/order_status_screen.dart';
import 'package:yesdhobi_ridervendor/screens/dropoff_confirmed_screen.dart';
import 'package:yesdhobi_ridervendor/services/rider_api_service.dart';

class ConfirmPickupScreen extends StatefulWidget {
  final OrderFlowState orderState;

  const ConfirmPickupScreen({
    super.key,
    required this.orderState,
  });

  @override
  State<ConfirmPickupScreen> createState() => _ConfirmPickupScreenState();
}

class _ConfirmPickupScreenState extends State<ConfirmPickupScreen> {
  String _otp = '';
  int _countdownSeconds = 28;
  Timer? _timer;
  Timer? _paymentPollTimer;
  bool _submitting = false;
  bool _collectingCod = false;
  bool _refreshingPayment = false;

  late String _paymentMethod;
  late String _paymentStatus;
  late bool _codCollected;
  late double _finalTotal;

  bool get _isDeliveryLeg =>
      widget.orderState.isDeliveryLeg ||
      widget.orderState.rawStatus == 'OUT_FOR_DELIVERY';

  bool get _requiresOnlinePaymentBeforePickup =>
      !_isDeliveryLeg &&
      _paymentMethod != 'COD' &&
      _paymentStatus != 'PAID';

  bool get _requiresCodCollectionBeforeDelivery =>
      _isDeliveryLeg &&
      _paymentMethod == 'COD' &&
      !_codCollected &&
      _paymentStatus != 'PAID';

  String get _targetId =>
      (widget.orderState.rawOrderId != null &&
              widget.orderState.rawOrderId!.isNotEmpty)
          ? widget.orderState.rawOrderId!
          : widget.orderState.orderId.replaceFirst('#', '');

  @override
  void initState() {
    super.initState();
    _paymentMethod = widget.orderState.paymentMethod.toUpperCase();
    _paymentStatus = widget.orderState.paymentStatus.toUpperCase();
    _codCollected = widget.orderState.codCashCollected;
    _finalTotal = widget.orderState.estimatedPrice;

    _startCountdownTimer();
    _refreshLiveOrder();
    if (_requiresOnlinePaymentBeforePickup) {
      _paymentPollTimer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => _refreshLiveOrder(),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _paymentPollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshLiveOrder() async {
    if (_targetId.isEmpty || _refreshingPayment) return;
    _refreshingPayment = true;
    try {
      final fresh = await RiderApiService.instance.getRiderOrderDetails(_targetId);
      if (!mounted || fresh.isEmpty) return;
      final parsed = OrderFlowState.fromApiJson(fresh);
      setState(() {
        _paymentMethod = parsed.paymentMethod.toUpperCase();
        _paymentStatus = parsed.paymentStatus.toUpperCase();
        _codCollected = parsed.codCashCollected;
        _finalTotal = parsed.estimatedPrice;
        widget.orderState.paymentMethod = _paymentMethod;
        widget.orderState.paymentStatus = _paymentStatus;
        widget.orderState.codCashCollected = _codCollected;
        widget.orderState.estimatedPrice = _finalTotal;
      });
      if (_paymentStatus == 'PAID') {
        _paymentPollTimer?.cancel();
      }
    } catch (_) {
    } finally {
      _refreshingPayment = false;
    }
  }

  Future<void> _confirmCodCashReceived() async {
    if (_collectingCod) return;
    setState(() => _collectingCod = true);
    try {
      await RiderApiService.instance.collectCodPayment(_targetId);
      if (!mounted) return;
      setState(() {
        _codCollected = true;
        _paymentStatus = 'PAID';
        widget.orderState.codCashCollected = true;
        widget.orderState.paymentStatus = 'PAID';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cash payment confirmed! Delivery OTP unlocked on customer app.'),
          backgroundColor: Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception:', '').trim()),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _collectingCod = false);
    }
  }

  void _startCountdownTimer() {
    _timer?.cancel();
    setState(() {
      _countdownSeconds = 28;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdownSeconds > 0) {
        setState(() {
          _countdownSeconds--;
        });
      } else {
        _timer?.cancel();
      }
    });
  }

  void _resendOtp() {
    if (_countdownSeconds == 0) {
      _startCountdownTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('OTP resent successfully to customer.'),
          backgroundColor: AppTheme.primaryColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  Future<void> _verifyAndProceed() async {
    if (_submitting) return;
    if (_requiresOnlinePaymentBeforePickup) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Waiting for customer to complete online payment first.'),
          backgroundColor: Color(0xFFF59E0B),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_requiresCodCollectionBeforeDelivery) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Confirm Cash/UPI received first so customer gets Delivery OTP.'),
          backgroundColor: Color(0xFFF59E0B),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_otp.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter a valid 4-digit OTP.'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      if (_isDeliveryLeg) {
        await RiderApiService.instance.confirmDelivery(
          _targetId,
          _otp,
          collectedCash: true,
        );
      } else {
        final res = await RiderApiService.instance.confirmPickup(_targetId, _otp);
        if (res['vendor'] != null && res['vendor'] is Map) {
          final v = res['vendor'] as Map<String, dynamic>;
          widget.orderState.vendorName =
              v['name']?.toString() ?? v['shopName']?.toString() ?? widget.orderState.vendorName;
          widget.orderState.vendorAddress =
              v['address']?.toString() ?? v['shopAddress']?.toString() ?? widget.orderState.vendorAddress;
          widget.orderState.vendorPhone = v['phone']?.toString() ?? widget.orderState.vendorPhone;
          widget.orderState.vendorRating =
              (v['rating'] as num?)?.toDouble() ?? widget.orderState.vendorRating;
          widget.orderState.vendorLatitude =
              (v['lat'] as num?)?.toDouble() ?? (v['latitude'] as num?)?.toDouble() ?? widget.orderState.vendorLatitude;
          widget.orderState.vendorLongitude =
              (v['lng'] as num?)?.toDouble() ?? (v['longitude'] as num?)?.toDouble() ?? widget.orderState.vendorLongitude;
        }
      }
    } catch (e) {
      debugPrint('OTP confirmation failed: $e');
      if (!mounted) return;
      setState(() => _submitting = false);
      final err = e.toString().replaceAll('Exception:', '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err.isEmpty ? 'Could not confirm OTP. Please try again.' : err),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    if (_isDeliveryLeg) {
      widget.orderState.stage = DeliveryStage.delivered;
      widget.orderState.rawStatus = 'DELIVERED';
      widget.orderState.customerOtp = _otp;
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => DropoffConfirmedScreen(orderState: widget.orderState),
        ),
      );
    } else {
      widget.orderState.stage = DeliveryStage.outForDrop;
      widget.orderState.customerOtp = _otp;
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OrderStatusScreen(orderState: widget.orderState),
        ),
      );
    }
  }

  String get _formattedCountdown {
    final minutes = (_countdownSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_countdownSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final bool isDeliveryLeg = _isDeliveryLeg;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const CustomBackButton(),
        title: Text(
          isDeliveryLeg ? 'Confirm Delivery' : 'Confirm Pickup',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Live Payment Status / COD Collection Card
                    _buildPaymentGateBanner(),
                    const SizedBox(height: 18),

                    Center(
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: isDeliveryLeg ? const Color(0xFFECFDF5) : const Color(0xFFEEF2FF),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: isDeliveryLeg ? const Color(0xFFD1FAE5) : const Color(0xFFDBEAFE),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            isDeliveryLeg
                                ? Icons.check_circle_outline_rounded
                                : Icons.lock_outline_rounded,
                            color: isDeliveryLeg
                                ? const Color(0xFF10B981)
                                : const Color(0xFF3B82F6),
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    Text(
                      isDeliveryLeg
                          ? 'Enter Delivery Confirmation OTP'
                          : 'Enter Pickup Confirmation OTP',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Text(
                        isDeliveryLeg
                            ? 'Ask the customer for their 4-digit Delivery OTP once payment is settled.'
                            : 'Ask the customer for their 4-digit Pickup OTP after confirming clothes.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF64748B),
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    OtpInput(
                      length: 4,
                      initialValue: '',
                      onChanged: (val) => setState(() => _otp = val),
                      onCompleted: (val) => setState(() => _otp = val),
                    ),
                    const SizedBox(height: 24),

                    GestureDetector(
                      onTap: _resendOtp,
                      child: Text(
                        'Resend OTP',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: _countdownSeconds == 0
                              ? AppTheme.primaryColor
                              : AppTheme.primaryColor.withValues(alpha: 0.8),
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _countdownSeconds > 0
                          ? 'Resend in $_formattedCountdown'
                          : 'You can resend now',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: (_submitting ||
                          _requiresOnlinePaymentBeforePickup ||
                          _requiresCodCollectionBeforeDelivery)
                      ? null
                      : _verifyAndProceed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    isDeliveryLeg
                        ? 'Verify & Complete Delivery'
                        : 'Verify & Confirm Pickup',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
    );
  }

  Widget _buildPaymentGateBanner() {
    if (_requiresOnlinePaymentBeforePickup) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFD97706),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Waiting for Customer Online Payment (₹${_finalTotal.toInt()})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'The exact bill has been sent to the customer. Pickup OTP unlocks automatically once they pay.',
              style: TextStyle(fontSize: 12, color: Color(0xFF78350F)),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _refreshLiveOrder,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Check Payment Status'),
              ),
            ),
          ],
        ),
      );
    }

    if (_requiresCodCollectionBeforeDelivery) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Collect Pay on Delivery: ₹${_finalTotal.toInt()}',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: Color(0xFF92400E),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Collect Cash/UPI from the customer and tap below so their Delivery OTP generates.',
              style: TextStyle(fontSize: 12, color: Color(0xFF78350F)),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _collectingCod ? null : _confirmCodCashReceived,
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: Text(
                  _collectingCod
                      ? 'Confirming...'
                      : 'Confirm Cash Received (₹${_finalTotal.toInt()})',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final bool isPaidOnline = _paymentMethod != 'COD' && _paymentStatus == 'PAID';
    final bool isCodReady = _paymentMethod == 'COD';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isPaidOnline || _codCollected
            ? const Color(0xFFECFDF5)
            : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPaidOnline || _codCollected
              ? const Color(0xFFA7F3D0)
              : const Color(0xFFBFDBFE),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isPaidOnline || _codCollected
                ? Icons.verified_rounded
                : Icons.payments_outlined,
            size: 20,
            color: isPaidOnline || _codCollected
                ? const Color(0xFF059669)
                : const Color(0xFF2563EB),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isPaidOnline
                  ? 'Online Payment Confirmed (₹${_finalTotal.toInt()}) ✓'
                  : _codCollected
                      ? 'Payment Settled (₹${_finalTotal.toInt()}) ✓ — Ask Delivery OTP'
                      : isCodReady
                          ? 'Pay on Delivery (₹${_finalTotal.toInt()}) — Proceed with Pickup OTP'
                          : 'Bill Total: ₹${_finalTotal.toInt()}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isPaidOnline || _codCollected
                    ? const Color(0xFF065F46)
                    : const Color(0xFF1E40AF),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
