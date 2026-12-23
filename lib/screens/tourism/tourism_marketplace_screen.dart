import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/status_card.dart';

class TourismMarketplaceScreen extends StatefulWidget {
  final int initialTab;
  const TourismMarketplaceScreen({super.key, this.initialTab = 0});

  @override
  State<TourismMarketplaceScreen> createState() =>
      _TourismMarketplaceScreenState();
}

class _TourismMarketplaceScreenState extends State<TourismMarketplaceScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  late final TabController _tabCtrl;
  late final Razorpay _razorpay;

  bool _loading = true;
  String? _selectedKind;
  List<Map<String, dynamic>> _packages = [];
  List<Map<String, dynamic>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaySuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPayError);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final pkgs = await _api.getTourismPackages(kind: _selectedKind);
      final bookings = await _api.getMyTourismBookings();
      if (mounted) {
        setState(() {
          _packages = pkgs;
          _bookings = bookings;
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _onPaySuccess(PaymentSuccessResponse res) async {
    try {
      await _api.verifyTourismPayment(
        orderId: res.orderId ?? '',
        paymentId: res.paymentId ?? '',
        signature: res.signature ?? '',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking payment confirmed!'),
            backgroundColor: AppTheme.successGreen,
          ),
        );
        _load();
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  void _onPayError(PaymentFailureResponse res) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message ?? 'Payment cancelled or failed.')),
      );
    }
  }

  Future<void> _payBooking(String bookingId, String title) async {
    try {
      final order = await _api.createTourismOrder(bookingId);
      final key = (order['keyId'] ?? order['key'] ?? '').toString();
      final orderId = (order['orderId'] ?? order['id'] ?? '').toString();
      final amount = (order['amountPaise'] ?? order['amount'] ?? 0);
      if (key.isEmpty || orderId.isEmpty) {
        throw ApiException(message: 'Could not start payment order.');
      }
      final prefill = (order['prefill'] as Map?)?.cast<String, dynamic>() ?? {};
      _razorpay.open({
        'key': key,
        'amount': amount,
        'currency': order['currency'] ?? 'INR',
        'name': 'Rajgir Marathon Tourism',
        'description': title,
        'order_id': orderId,
        'prefill': {
          'name': prefill['name'] ?? '',
          'email': prefill['email'] ?? '',
          'contact': prefill['contact'] ?? '',
        },
        'theme': {'color': '#E51922'},
      });
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start payment.')),
        );
      }
    }
  }

  Future<void> _cancelBooking(String id) async {
    try {
      await _api.cancelMyTourismBooking(id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Booking cancelled.')));
        _load();
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _openBookingSheet(Map<String, dynamic> pkg) async {
    final user = await SessionStorage.getCachedUser();
    final kind = (pkg['kind'] ?? 'STAY').toString().toUpperCase();
    final isStay = kind == 'STAY';
    final startCtrl = TextEditingController(
      text: (pkg['availableFrom'] ?? '2027-11-20').toString(),
    );
    final endCtrl = TextEditingController(
      text: (pkg['availableTo'] ?? '2027-11-22').toString(),
    );
    final unitsCtrl = TextEditingController(text: '1');
    final guestsCtrl = TextEditingController(text: '2');
    final nameCtrl = TextEditingController(text: user?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: user?.phone ?? '');
    final notesCtrl = TextEditingController();
    bool submitting = false;

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pkg['title'] as String? ?? 'Book Package',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '₹${pkg['priceInr'] ?? 0} ${isStay ? "/ night" : "/ person"}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: startCtrl,
                          label: 'Start (YYYY-MM-DD)',
                        ),
                      ),
                      if (isStay) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: endCtrl,
                            label: 'End (YYYY-MM-DD)',
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: unitsCtrl,
                          label: isStay ? 'Rooms' : 'Places',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      if (isStay) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: guestsCtrl,
                            label: 'Guests',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(controller: nameCtrl, label: 'Guest Name'),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: phoneCtrl,
                    label: 'Phone',
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: notesCtrl,
                    label: 'Special Requests (optional)',
                  ),
                  const SizedBox(height: 16),
                  CustomButton(
                    text: 'Send Booking Request',
                    isLoading: submitting,
                    width: double.infinity,
                    onPressed: () async {
                      setSheet(() => submitting = true);
                      try {
                        await _api.createTourismBooking({
                          'packageId': pkg['id'],
                          'startDate': startCtrl.text.trim(),
                          if (isStay) 'endDate': endCtrl.text.trim(),
                          'units': int.tryParse(unitsCtrl.text.trim()) ?? 1,
                          if (isStay)
                            'guests': int.tryParse(guestsCtrl.text.trim()) ?? 1,
                          'guestName': nameCtrl.text.trim(),
                          'guestPhone': phoneCtrl.text.trim(),
                          if (notesCtrl.text.trim().isNotEmpty)
                            'specialRequests': notesCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Booking requested! Pay once the partner accepts.',
                              ),
                              backgroundColor: AppTheme.successGreen,
                            ),
                          );
                          _tabCtrl.animateTo(1);
                          _load();
                        }
                      } on ApiException catch (e) {
                        setSheet(() => submitting = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx)
                              .showSnackBar(SnackBar(content: Text(e.message)));
                        }
                      } catch (_) {
                        setSheet(() => submitting = false);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Stays & Tourism'),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: AppTheme.crimsonPrimary,
          unselectedLabelColor: AppTheme.slateMuted,
          indicatorColor: AppTheme.crimsonPrimary,
          tabs: [
            const Tab(
              icon: Icon(Icons.hotel_rounded, size: 18),
              text: 'Explore',
            ),
            Tab(
              icon: const Icon(Icons.receipt_long_rounded, size: 18),
              text: 'My Bookings (${_bookings.length})',
            ),
          ],
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : TabBarView(
              controller: _tabCtrl,
              children: [_buildExploreTab(), _buildBookingsTab()],
            ),
    );
  }

  Widget _buildExploreTab() {
    const kinds = [
      (null, 'All'),
      ('STAY', 'Stays'),
      ('PACKAGE', 'Packages'),
      ('TRANSPORT', 'Transport'),
      ('TOUR', 'Tours'),
    ];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: kinds.map((k) {
                final active = _selectedKind == k.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(k.$2),
                    selected: active,
                    selectedColor: AppTheme.crimsonSoft,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: active
                          ? AppTheme.crimsonPrimary
                          : AppTheme.obsidianHeadings,
                    ),
                    onSelected: (_) {
                      setState(() => _selectedKind = k.$1);
                      _load();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          if (_packages.isEmpty)
            const StatusCard(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'No approved tourism packages yet. Check back soon!',
                    style: TextStyle(color: AppTheme.slateMuted),
                  ),
                ),
              ),
            )
          else
            ..._packages.map(_buildPackageCard),
        ],
      ),
    );
  }

  Widget _buildPackageCard(Map<String, dynamic> p) {
    final photoUrl = (p['photoUrl'] as String?)?.trim();
    final includes = ((p['includes'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final discount = (p['runnerDiscountPct'] as num?)?.toInt() ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photoUrl != null && photoUrl.isNotEmpty)
            Image.network(
              photoUrl,
              height: 150,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.stupaGoldLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        (p['kind'] ?? 'STAY').toString(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.stupaGoldDark,
                        ),
                      ),
                    ),
                    if (discount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.crimsonSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$discount% Runner Off',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.crimsonPrimary,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Text(
                      '₹${p['priceInr'] ?? 0}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  p['title'] as String? ?? '',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  p['summary'] as String? ?? '',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.slateMuted,
                  ),
                ),
                if (includes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: includes
                        .take(4)
                        .map(
                          (item) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.inputFill,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Text(
                              item,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 12),
                CustomButton(
                  text: 'Book Now',
                  width: double.infinity,
                  onPressed: () => _openBookingSheet(p),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingsTab() {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_bookings.isEmpty)
            const StatusCard(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'No tourism bookings yet.',
                    style: TextStyle(color: AppTheme.slateMuted),
                  ),
                ),
              ),
            )
          else
            ..._bookings.map((b) {
              final status = (b['status'] ?? 'REQUESTED')
                  .toString()
                  .toUpperCase();
              final pkgTitle =
                  (b['package'] as Map?)?['title'] as String? ??
                  b['packageTitle'] as String? ??
                  'Booking';
              final canPay = status == 'AWAITING_PAYMENT';
              final canCancel =
                  status == 'REQUESTED' ||
                  status == 'AWAITING_PAYMENT' ||
                  status == 'CONFIRMED';
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                child: StatusCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pkgTitle,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.crimsonSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              status,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.crimsonPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${b['startDate'] ?? ''} · ${b['units'] ?? 1} unit(s) · ₹${b['totalInr'] ?? b['amountInr'] ?? 0}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      if (canPay || canCancel) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            if (canPay)
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () =>
                                      _payBooking(b['id'].toString(), pkgTitle),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.crimsonPrimary,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Pay Now'),
                                ),
                              ),
                            if (canPay && canCancel) const SizedBox(width: 8),
                            if (canCancel)
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () =>
                                      _cancelBooking(b['id'].toString()),
                                  child: const Text('Cancel'),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
