import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/payment_model.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import 'runner_pass_view.dart';
import 'runner_choose_race_screen.dart';
import '../../widgets/ui.dart';

/// Pays for a saved race (a checkout). The registration only exists once the payment is
/// confirmed (pay-first), so this screen reads GET runners/me/checkout and shows the pass after.
class RunnerPaymentScreen extends StatefulWidget {
  /// The checkout to pay; the latest one when null.
  final String? checkoutId;

  /// Kept for older call sites: only used as a fallback for what to show while loading.
  final RunnerRegistration? registration;
  const RunnerPaymentScreen({super.key, this.checkoutId, this.registration});

  @override
  State<RunnerPaymentScreen> createState() => _RunnerPaymentScreenState();
}

class _RunnerPaymentScreenState extends State<RunnerPaymentScreen> {
  final ApiClient _api = ApiClient();
  late final Razorpay _razorpay;

  bool _isProcessing = false;
  String? _errorMessage;

  /// Razorpay took the payment but we could not confirm it yet; the server confirms it by itself.
  bool _unconfirmed = false;
  bool _checking = false;

  /// Set once the payment is confirmed: shows the runner pass.
  RunnerRegistration? _confirmed;

  /// What is being paid for, read from the checkout.
  RunnerRegistration? _view;
  String? _checkoutId;
  String? _paidRegNo;
  bool _loading = true;
  bool _nothing = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    _loadCheckout();
  }

  Future<void> _loadCheckout() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final c = await _api.getRunnerCheckout(id: widget.checkoutId);
      if (!mounted) return;
      if (c == null) {
        setState(() {
          _nothing = true;
          _loading = false;
        });
        return;
      }
      _checkoutId = c['checkoutId'] as String?;
      _paidRegNo = c['registrationNumber'] as String?;
      setState(() {
        _view = RunnerRegistration.fromJson(c);
        _loading = false;
      });
      if (_paidRegNo != null) await _showIfPaid();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = e is ApiException
              ? e.message
              : 'Could not load your race. Please try again.';
        });
      }
    }
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  /// Shows the pass and returns true once the race is paid (the registration then exists).
  Future<bool> _showIfPaid() async {
    var regNo = _paidRegNo;
    if (regNo == null) {
      final c = await _api.getRunnerCheckout(id: _checkoutId);
      regNo = c?['registrationNumber'] as String?;
    }
    if (regNo == null) return false;
    _paidRegNo = regNo;
    final fresh = await _api.getRunnerMe(registrationNumber: regNo);
    if (fresh == null || fresh.paymentStatus != 'CONFIRMED') return false;
    if (mounted) {
      setState(() {
        _confirmed = fresh;
        _isProcessing = false;
        _unconfirmed = false;
        _errorMessage = null;
      });
    }
    return true;
  }

  Future<void> _checkStatus() async {
    setState(() => _checking = true);
    try {
      final paid = await _showIfPaid();
      if (!paid && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Not confirmed yet. Please check again in a few minutes.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not check the payment. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _startCheckout() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _unconfirmed = false;
    });

    try {
      final raw = await _api.createRunnerPaymentOrder(checkoutId: _checkoutId);
      final order = RunnerOrderResponse.fromJson(raw);

      if (order.keyId.isEmpty || order.orderId.isEmpty) {
        throw ApiException(
          message: 'Invalid payment order received from server.',
        );
      }

      final options = {
        'key': order.keyId,
        'amount': order.amountPaise,
        'currency': order.currency,
        'name': 'Rajgir Marathon 2027',
        'description': '${_view!.distance} ${_view!.raceTitle}',
        'order_id': order.orderId,
        'prefill': {
          'name': order.prefill.name,
          'email': order.prefill.email,
          'contact': order.prefill.contact,
        },
        'theme': {'color': '#E31B23'},
      };

      _razorpay.open(options);
    } on ApiException catch (e) {
      if (e.statusCode == 409) {
        // Already paid, for example confirmed while this screen was open.
        try {
          if (await _showIfPaid()) return;
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Could not initiate Razorpay checkout. Please try again.';
        });
      }
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    if (!mounted) return;
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final orderId = response.orderId ?? '';
      final paymentId = response.paymentId ?? '';
      final signature = response.signature ?? '';

      final verified = await _api.verifyRunnerPayment(
        razorpayOrderId: orderId,
        razorpayPaymentId: paymentId,
        razorpaySignature: signature,
      );
      _paidRegNo = verified['registrationNumber'] as String? ?? _paidRegNo;
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _unconfirmed = true;
          _errorMessage = e is ApiException ? e.message : null;
        });
      }
      return;
    }
    // Verified. The pass needs the QR token, which is only handed out after payment.
    try {
      if (await _showIfPaid()) return;
    } catch (_) {}
    // Paid, but the pass could not be read yet: say so and let them check again.
    if (mounted) {
      setState(() {
        _isProcessing = false;
        _unconfirmed = true;
      });
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    if (!mounted) return;
    setState(() {
      _isProcessing = false;
      _errorMessage = response.message?.isNotEmpty == true
          ? response.message!
          : 'Payment was cancelled or failed. No amount was confirmed.';
    });
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Redirecting to ${response.walletName ?? 'external wallet'}...',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Payment')),
        body: const SkeletonList(count: 3, height: 120),
      );
    }
    if (_nothing || _loadError != null || _view == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Payment')),
        body: Center(
          child: SingleChildScrollView(
            child: _loadError != null
                ? ErrorState(message: _loadError!, onRetry: _loadCheckout)
                : EmptyState(
                    icon: Icons.flag_outlined,
                    title: 'Nothing waiting for payment',
                    message: 'Choose a race first. You pay for it right after, and your registration is confirmed once the payment goes through.',
                    actionLabel: 'Choose a race',
                    onAction: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => const RunnerChooseRaceScreen(),
                      ),
                    ),
                  ),
          ),
        ),
      );
    }
    final reg = _view!;
    final gstAmount = RunnerOrderResponse.gstShareOfInclusive(reg.netAmount);
    final taxableAmount = reg.netAmount - gstAmount;

    if (_confirmed != null) {
      return RunnerPassView(
        registration: _confirmed!,
        onDone: () => Navigator.of(context).pop(true),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Payment')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Summary Header Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppTheme.heroGradient,
                  borderRadius: BorderRadius.circular(AppTheme.rXl - 4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        MetricBadge(
                          label: reg.distance,
                          variant: BadgeVariant.primary,
                        ),
                        const MetricBadge(
                          label: 'Payment pending',
                          variant: BadgeVariant.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      reg.raceTitle,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your race is saved. Your registration is confirmed as soon as the payment goes through.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            'TOTAL PAYABLE',
                            style: TextStyle(
                              color: AppTheme.stupaGold,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              '₹${reg.netAmount}',
                              style: const TextStyle(
                                fontFamily: AppTheme.displayFamily,
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_unconfirmed) ...[
                StatusCard(
                  backgroundColor: AppTheme.stupaGoldLight,
                  border: Border.all(color: AppTheme.stupaGoldBorder),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'We could not confirm your payment yet',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_errorMessage == null ? '' : '$_errorMessage '}If money was deducted, your registration is confirmed automatically within a few minutes. Check the status below.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.charcoalBody,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      CustomButton(
                        text: 'Check payment status',
                        icon: Icons.refresh_rounded,
                        width: double.infinity,
                        isLoading: _checking,
                        onPressed: _checkStatus,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.crimsonSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.crimsonBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: AppTheme.crimsonPrimary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: AppTheme.crimsonPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Detailed GST & Fee Breakdown
              StatusCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Invoice & Fee Breakdown',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _row(
                      'Base Category Fee (${reg.distance})',
                      '₹${reg.baseFee}',
                    ),
                    ...reg.selectedAddons.map(
                      (a) => _row('+ ${a.title}', '₹${a.price}'),
                    ),
                    if ((reg.discountAmount ?? 0) > 0)
                      _row(
                        'Coupon Discount (${reg.couponCode ?? 'APPLIED'})',
                        '-₹${reg.discountAmount}',
                        valueColor: AppTheme.successGreen,
                      ),
                    const Divider(height: 22),
                    _row('Taxable Value', '₹$taxableAmount', muted: true),
                    _row(
                      'Included GST (${RunnerOrderResponse.gstRatePercent}%)',
                      '₹$gstAmount',
                      muted: true,
                    ),
                    const Divider(height: 22),
                    _row(
                      'Net Payable (GST Inclusive)',
                      '₹${reg.netAmount}',
                      isBold: true,
                      valueColor: AppTheme.crimsonPrimary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Security / Unlock Note
              StatusCard(
                backgroundColor: AppTheme.warmHeritage,
                border: Border.all(color: AppTheme.stupaGoldBorder),
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      color: AppTheme.stupaGoldDark,
                      size: 24,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Payments are processed securely by Razorpay. We never see your card or UPI details. Closed the payment window or the payment failed? Nothing is lost: tap Pay again. A deducted payment is confirmed automatically.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.charcoalBody,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              CustomButton(
                text: _unconfirmed
                    ? 'Try again: pay ₹${reg.netAmount}'
                    : 'Pay ₹${reg.netAmount} with Razorpay',
                icon: Icons.payment_rounded,
                variant: _unconfirmed
                    ? ButtonVariant.outline
                    : ButtonVariant.primary,
                isLoading: _isProcessing,
                width: double.infinity,
                onPressed: _startCheckout,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(
    String label,
    String value, {
    bool isBold = false,
    bool muted = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: muted ? 12 : 13,
                fontWeight: isBold ? FontWeight.w600 : FontWeight.w500,
                color: isBold ? AppTheme.obsidianHeadings : AppTheme.slateMuted,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 16 : (muted ? 12 : 14),
              fontWeight: isBold ? FontWeight.w600 : FontWeight.w600,
              color:
                  valueColor ??
                  (muted ? AppTheme.slateMuted : AppTheme.obsidianHeadings),
            ),
          ),
        ],
      ),
    );
  }
}
