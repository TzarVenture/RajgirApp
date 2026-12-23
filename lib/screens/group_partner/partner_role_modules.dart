import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

class SponsorPortalSection extends StatefulWidget {
  const SponsorPortalSection({super.key});

  @override
  State<SponsorPortalSection> createState() => _SponsorPortalSectionState();
}

class _SponsorPortalSectionState extends State<SponsorPortalSection> {
  final _api = ApiClient();
  bool _loading = true;
  List<Map<String, dynamic>> _offers = [];
  List<Map<String, dynamic>> _giveaways = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getSponsorSubmissions();
      if (mounted) {
        setState(() {
          _offers = ((res['offers'] as List?) ?? const [])
              .map((e) => (e as Map).cast<String, dynamic>())
              .toList();
          _giveaways = ((res['giveaways'] as List?) ?? const [])
              .map((e) => (e as Map).cast<String, dynamic>())
              .toList();
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openCreateOffer() async {
    final titleCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Hydration & Nutrition');
    final valueCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    bool saving = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (_, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'New Sponsorship Offer',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(controller: titleCtrl, label: 'Offer Title'),
                  const SizedBox(height: 10),
                  CustomTextField(controller: catCtrl, label: 'Category'),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: valueCtrl,
                    label: 'Estimated Value (optional)',
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: descCtrl,
                    label: 'Description (min 10 chars)',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 14),
                  CustomButton(
                    text: 'Submit Offer',
                    isLoading: saving,
                    width: double.infinity,
                    onPressed: () async {
                      setSheet(() => saving = true);
                      try {
                        await _api.createSponsorOffer({
                          'title': titleCtrl.text.trim(),
                          'offerCategory': catCtrl.text.trim(),
                          'description': descCtrl.text.trim(),
                          if (valueCtrl.text.trim().isNotEmpty)
                            'estimatedValue': valueCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        _load();
                      } on ApiException catch (e) {
                        setSheet(() => saving = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx)
                              .showSnackBar(SnackBar(content: Text(e.message)));
                        }
                      } catch (_) {
                        setSheet(() => saving = false);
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

  Future<void> _openCreateGiveaway() async {
    final titleCtrl = TextEditingController();
    final channelCtrl = TextEditingController(text: 'KIT_BAG');
    final qtyCtrl = TextEditingController(text: '1,000 units');
    final couponCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    bool saving = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (_, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'New Sponsor Giveaway',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: titleCtrl,
                    label: 'Giveaway Title',
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: channelCtrl,
                    label: 'Channel (KIT_BAG / EXPO / DIGITAL)',
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(controller: qtyCtrl, label: 'Quantity'),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: couponCtrl,
                    label: 'Coupon Code (optional)',
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: descCtrl,
                    label: 'Description (min 10 chars)',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 14),
                  CustomButton(
                    text: 'Submit Giveaway',
                    isLoading: saving,
                    width: double.infinity,
                    onPressed: () async {
                      setSheet(() => saving = true);
                      try {
                        await _api.createSponsorGiveaway({
                          'title': titleCtrl.text.trim(),
                          'distributionChannel': channelCtrl.text.trim(),
                          'quantity': qtyCtrl.text.trim(),
                          'description': descCtrl.text.trim(),
                          if (couponCtrl.text.trim().isNotEmpty)
                            'couponCode': couponCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        _load();
                      } on ApiException catch (e) {
                        setSheet(() => saving = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx)
                              .showSnackBar(SnackBar(content: Text(e.message)));
                        }
                      } catch (_) {
                        setSheet(() => saving = false);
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
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Sponsor Offers',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              onPressed: _openCreateOffer,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Offer'),
            ),
          ],
        ),
        if (_offers.isEmpty)
          const StatusCard(
            child: Text(
              'No sponsorship offers submitted yet.',
              style: TextStyle(color: AppTheme.slateMuted),
            ),
          )
        else
          ..._offers.map(
            (o) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: StatusCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            o['title'] as String? ?? '',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        MetricBadge(
                          label: (o['status'] ?? 'PENDING').toString(),
                          variant: BadgeVariant.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${o['offerCategory'] ?? ''} ${o['estimatedValue'] != null ? "· ${o['estimatedValue']}" : ""}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    if (o['adminNotes'] != null &&
                        '${o['adminNotes']}'.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Admin: ${o['adminNotes']}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.crimsonPrimary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Giveaways',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              onPressed: _openCreateGiveaway,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Giveaway'),
            ),
          ],
        ),
        if (_giveaways.isEmpty)
          const StatusCard(
            child: Text(
              'No giveaways submitted yet.',
              style: TextStyle(color: AppTheme.slateMuted),
            ),
          )
        else
          ..._giveaways.map(
            (g) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: StatusCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g['title'] as String? ?? '',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${g['distributionChannel'] ?? ''} · ${g['quantity'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    MetricBadge(
                      label: (g['status'] ?? 'PENDING').toString(),
                      variant: BadgeVariant.neutral,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class VendorPortalSection extends StatefulWidget {
  const VendorPortalSection({super.key});

  @override
  State<VendorPortalSection> createState() => _VendorPortalSectionState();
}

class _VendorPortalSectionState extends State<VendorPortalSection> {
  final _api = ApiClient();
  late final Razorpay _razorpay;
  bool _loading = true;
  Map<String, dynamic> _stallsData = {};
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaySuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPayError);
    _load();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final stalls = await _api.getVendorStalls();
      final orders = await _api.getVendorOrders();
      if (mounted) {
        setState(() {
          _stallsData = stalls;
          _orders = orders;
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _onPaySuccess(PaymentSuccessResponse res) async {
    try {
      await _api.verifyVendorStallPayment(
        orderId: res.orderId ?? '',
        paymentId: res.paymentId ?? '',
        signature: res.signature ?? '',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Expo stall booked!'),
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
        SnackBar(content: Text(res.message ?? 'Payment cancelled.')),
      );
    }
  }

  Future<void> _buyStall(String stallId, String label) async {
    try {
      final order = await _api.createVendorStallOrder(stallId);
      final key = (order['keyId'] ?? order['key'] ?? '').toString();
      final orderId = (order['orderId'] ?? order['id'] ?? '').toString();
      final amount = order['amountPaise'] ?? order['amount'] ?? 0;
      if (key.isEmpty || orderId.isEmpty) {
        throw ApiException(message: 'Invalid payment order.');
      }
      final prefill = (order['prefill'] as Map?)?.cast<String, dynamic>() ?? {};
      _razorpay.open({
        'key': key,
        'amount': amount,
        'currency': order['currency'] ?? 'INR',
        'name': 'Rajgir Marathon Expo',
        'description': 'Expo Stall $label',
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
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(),
        ),
      );
    }
    final vendorInfo =
        (_stallsData['vendor'] as Map?)?.cast<String, dynamic>() ?? {};
    final allocated = (_stallsData['allocatedStall'] as Map?)
        ?.cast<String, dynamic>();
    final available =
        ((_stallsData['availableStalls'] ?? _stallsData['stalls']) as List? ??
                const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
    final fssaiVerified = vendorInfo['complianceVerifiedAt'] != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatusCard(
          child: Row(
            children: [
              Icon(
                fssaiVerified
                    ? Icons.verified_rounded
                    : Icons.assignment_late_outlined,
                color: fssaiVerified
                    ? AppTheme.successGreen
                    : AppTheme.stupaGoldDark,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FSSAI Compliance',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      fssaiVerified ? 'Verified by Admin' : 'Upload FSSAI certificate (PDF, JPEG or PNG) in your profile compliance card if food stall',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (allocated != null) ...[
          const Text(
            'My Allocated Stall',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          StatusCard(
            backgroundColor: AppTheme.warmHeritage,
            border: Border.all(color: AppTheme.stupaGoldBorder),
            child: Row(
              children: [
                const Icon(
                  Icons.storefront_rounded,
                  color: AppTheme.stupaGoldDark,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stall ${allocated['stallNumber'] ?? allocated['number'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '${allocated['expoZone'] ?? allocated['zone'] ?? 'Expo Zone'} · ${allocated['stallSize'] ?? allocated['size'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const MetricBadge(
                  label: 'ALLOCATED',
                  variant: BadgeVariant.success,
                ),
              ],
            ),
          ),
        ] else ...[
          const Text(
            'Available Expo Stalls',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (available.isEmpty)
            const StatusCard(
              child: Text(
                'No stalls released for booking right now.',
                style: TextStyle(color: AppTheme.slateMuted),
              ),
            )
          else
            ...available.map((s) {
              final numLabel = (s['stallNumber'] ?? s['number'] ?? 'Stall')
                  .toString();
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                child: StatusCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Stall $numLabel',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${s['stallSize'] ?? s['size'] ?? ''} · ₹${s['feeInr'] ?? s['priceInr'] ?? 0}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.slateMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () =>
                            _buyStall(s['id'].toString(), numLabel),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.crimsonPrimary,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Book'),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
        if (_orders.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Stall Payments',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ..._orders.map(
            (o) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: StatusCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '₹${o['amount'] ?? o['amountInr'] ?? 0} · ${o['stallNumber'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    MetricBadge(
                      label: (o['status'] ?? 'PAID').toString(),
                      variant: BadgeVariant.success,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class TourismPartnerPortalSection extends StatefulWidget {
  const TourismPartnerPortalSection({super.key});

  @override
  State<TourismPartnerPortalSection> createState() =>
      _TourismPartnerPortalSectionState();
}

class _TourismPartnerPortalSectionState
    extends State<TourismPartnerPortalSection> {
  final _api = ApiClient();
  bool _loading = true;
  List<Map<String, dynamic>> _packages = [];
  List<Map<String, dynamic>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = await _api.getTourismPartnerPackages();
      final b = await _api.getTourismPartnerBookings();
      if (mounted) {
        setState(() {
          _packages = p;
          _bookings = b;
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  /// Package cover photo (POST tourism/partner/packages/:id/photo; JPEG/PNG/WebP up to 3 MB).
  Future<void> _pickPackagePhoto(String id) async {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 3 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The photo must be 3 MB or smaller.')),
      );
      return;
    }
    try {
      await _api.uploadTourismPackagePhoto(id, bytes, f.name);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Package photo updated.')));
      }
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _openCreatePackage() async {
    final titleCtrl = TextEditingController();
    final summaryCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '3500');
    final capCtrl = TextEditingController(text: '10');
    final includesCtrl = TextEditingController(text: 'Breakfast, Wi-Fi');
    final discountCtrl = TextEditingController(text: '10');
    final guestsCtrl = TextEditingController(text: '2');
    final nightsCtrl = TextEditingController(text: '1');
    final minNightsCtrl = TextEditingController(text: '1');
    final maxNightsCtrl = TextEditingController(text: '4');
    final fromCtrl = TextEditingController(text: '2027-11-19');
    final toCtrl = TextEditingController(text: '2027-11-23');
    final policyCtrl = TextEditingController(
      text: 'Free cancellation until 7 days before arrival.',
    );
    String kind = 'STAY';
    int n(TextEditingController c, int d) => int.tryParse(c.text.trim()) ?? d;
    Future<void> pickDate(TextEditingController c) async {
      final d = await showDatePicker(
        context: context,
        initialDate: DateTime.tryParse(c.text) ?? DateTime(2027, 11, 19),
        firstDate: DateTime.now(),
        lastDate: DateTime(2030),
      );
      if (d != null) {
        c.text =
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      }
    }

    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (_, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'New Tourism Package',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: ['STAY', 'PACKAGE', 'TRANSPORT', 'TOUR'].map((k) {
                      return ChoiceChip(
                        label: Text(k),
                        selected: kind == k,
                        onSelected: (_) => setSheet(() => kind = k),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(controller: titleCtrl, label: 'Title'),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: summaryCtrl,
                    label: 'Short Summary (min 10 chars)',
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: descCtrl,
                    label: 'Description (min 20 chars)',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: priceCtrl,
                          label: 'Price (₹)',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: capCtrl,
                          label: 'Capacity / Day',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: includesCtrl,
                    label: 'What\'s included (comma separated)',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: discountCtrl,
                          label: 'Runner discount %',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: guestsCtrl,
                          label: 'Max guests / unit',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (kind == 'STAY')
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            controller: minNightsCtrl,
                            label: 'Min nights',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: maxNightsCtrl,
                            label: 'Max nights',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    )
                  else if (kind == 'PACKAGE')
                    CustomTextField(
                      controller: nightsCtrl,
                      label: 'Package length (nights)',
                      keyboardType: TextInputType.number,
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: fromCtrl,
                          label: 'Available from',
                          readOnly: true,
                          onTap: () => pickDate(fromCtrl),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: toCtrl,
                          label: 'Available to',
                          readOnly: true,
                          onTap: () => pickDate(toCtrl),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: policyCtrl,
                    label: 'Cancellation policy (min 10 chars)',
                    maxLines: 2,
                  ),
                  const SizedBox(height: 14),
                  CustomButton(
                    text: 'Save Draft',
                    isLoading: saving,
                    width: double.infinity,
                    onPressed: () async {
                      setSheet(() => saving = true);
                      try {
                        await _api.createTourismPartnerPackage({
                          'kind': kind,
                          'title': titleCtrl.text.trim(),
                          'summary': summaryCtrl.text.trim(),
                          'description': descCtrl.text.trim(),
                          'includes': includesCtrl.text
                              .split(',')
                              .map((e) => e.trim())
                              .where((e) => e.isNotEmpty)
                              .take(12)
                              .toList(),
                          'priceInr': n(priceCtrl, 1000),
                          'runnerDiscountPct': n(discountCtrl, 0).clamp(0, 90),
                          'capacityPerDay': n(capCtrl, 5),
                          'maxGuestsPerUnit': n(guestsCtrl, 2).clamp(1, 20),
                          'durationNights': kind == 'PACKAGE'
                              ? n(nightsCtrl, 1).clamp(0, 14)
                              : 0,
                          'minNights': kind == 'STAY'
                              ? n(minNightsCtrl, 1).clamp(1, 30)
                              : 1,
                          'maxNights': kind == 'STAY'
                              ? n(maxNightsCtrl, 4).clamp(1, 30)
                              : 1,
                          'availableFrom': fromCtrl.text.trim(),
                          'availableTo': toCtrl.text.trim(),
                          'cancellationPolicy': policyCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        _load();
                      } on ApiException catch (e) {
                        setSheet(() => saving = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx)
                              .showSnackBar(SnackBar(content: Text(e.message)));
                        }
                      } catch (_) {
                        setSheet(() => saving = false);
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
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'My Packages',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              onPressed: _openCreatePackage,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Package'),
            ),
          ],
        ),
        if (_packages.isEmpty)
          const StatusCard(
            child: Text(
              'No packages yet. Tap Add Package to create a listing.',
              style: TextStyle(color: AppTheme.slateMuted),
            ),
          )
        else
          ..._packages.map((p) {
            final status = (p['status'] ?? 'DRAFT').toString().toUpperCase();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: StatusCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            p['title'] as String? ?? '',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        MetricBadge(
                          label: status,
                          variant: status == 'APPROVED'
                              ? BadgeVariant.success
                              : BadgeVariant.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${p['kind'] ?? ''} · ₹${p['priceInr'] ?? 0}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (status == 'DRAFT' || status == 'REJECTED')
                          TextButton(
                            onPressed: () async {
                              await _api.submitTourismPartnerPackage(
                                p['id'].toString(),
                              );
                              _load();
                            },
                            child: const Text('Submit for Review'),
                          ),
                        if (status == 'APPROVED')
                          TextButton(
                            onPressed: () async {
                              await _api.withdrawTourismPartnerPackage(
                                p['id'].toString(),
                              );
                              _load();
                            },
                            child: const Text('Withdraw'),
                          ),
                        TextButton.icon(
                          onPressed: () =>
                              _pickPackagePhoto(p['id'].toString()),
                          icon: const Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 16,
                          ),
                          label: Text(
                            p['imageUrl'] != null
                                ? 'Change photo'
                                : 'Add photo',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 12),
        Text(
          'Guest Bookings (${_bookings.length})',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (_bookings.isEmpty)
          const StatusCard(
            child: Text(
              'No booking requests yet.',
              style: TextStyle(color: AppTheme.slateMuted),
            ),
          )
        else
          ..._bookings.map((b) {
            final status = (b['status'] ?? 'REQUESTED')
                .toString()
                .toUpperCase();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: StatusCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            b['guestName'] as String? ?? 'Guest',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        MetricBadge(
                          label: status,
                          variant: status == 'CONFIRMED'
                              ? BadgeVariant.success
                              : BadgeVariant.warning,
                        ),
                      ],
                    ),
                    Text(
                      '${b['startDate'] ?? ''} · ${b['units'] ?? 1} unit(s)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    if (status == 'REQUESTED') ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          ElevatedButton(
                            onPressed: () async {
                              await _api.acceptTourismBooking(
                                b['id'].toString(),
                              );
                              _load();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.successGreen,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Accept'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () async {
                              await _api.declineTourismBooking(
                                b['id'].toString(),
                                'Not available for selected dates',
                              );
                              _load();
                            },
                            child: const Text('Decline'),
                          ),
                        ],
                      ),
                    ] else if (status == 'CONFIRMED') ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          ElevatedButton(
                            onPressed: () async {
                              await _api.checkInTourismBooking(
                                b['id'].toString(),
                              );
                              _load();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.crimsonPrimary,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Check In'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () async {
                              await _api.noShowTourismBooking(
                                b['id'].toString(),
                              );
                              _load();
                            },
                            child: const Text('No Show'),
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
    );
  }
}
