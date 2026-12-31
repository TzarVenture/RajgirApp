import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart' show Json, formatInr;
import '../volunteer/volunteer_desk_screen.dart';
import '../../widgets/labeled_dropdown.dart';
import '../../widgets/modern_kit.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'portal_parts.dart';

/// What vendors may list (backend VENDOR_PRODUCT_KINDS).
const vendorProductKinds = {
  'FOOD': 'Food',
  'DRINK': 'Drink',
  'PACKAGED_FOOD': 'Packaged food',
  'APPAREL': 'Apparel',
  'GEAR': 'Running gear',
  'HANDMADE': 'Handmade',
  'SERVICE': 'Service',
  'OTHER': 'Other',
};

/// Vendor product list (website /dashboard/vendor/products). The organisers approve it before a
/// stall can be paid for.
class VendorProductsSection extends StatefulWidget {
  final ValueChanged<String> onOpen;
  final VoidCallback onChanged;
  const VendorProductsSection({
    super.key,
    required this.onOpen,
    required this.onChanged,
  });

  @override
  State<VendorProductsSection> createState() => _VendorProductsSectionState();
}

class _VendorProductsSectionState extends State<VendorProductsSection> {
  final _api = ApiClient();
  Json? _data;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _api.getVendorProducts();
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _do(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    if (await runWithSnack(context, action, success: success)) {
      await _load();
      widget.onChanged();
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Sends the list; an approved vendor with no stall yet may hold one while it is reviewed.
  Future<void> _submit(Json d) async {
    final canHold =
        d['vendorStatus'] != 'pending' &&
        d['heldStall'] == null &&
        d['allocatedStall'] == null;
    String? stallId;
    if (canHold) {
      final picked = await showAppSheet<String>(
        context,
        title: 'Hold a stall too?',
        builder: (_) => const _StallPicker(),
      );
      if (picked == null) return;
      stallId = picked.isEmpty ? null : picked;
    }
    await _do(
      () => _api.submitVendorProducts(stallId: stallId),
      stallId == null
          ? 'Sent for review.'
          : 'Sent for review. The stall is held for you.',
    );
  }

  void _openDesk() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => VolunteerDeskScreen(
        title: 'Expo desk',
        mineRole: 'VENDOR',
        emptyMessage:
            'Ask the expo desk about your products, stall or payment.',
        load: () async => rowsOf((await _api.getVendorMessages())['messages']),
        send: _api.sendVendorMessage,
      ),
    ),
  ).then((_) => _load());

  Future<void> _edit([Json? p]) async {
    final saved = await showAppSheet<Json>(
      context,
      title: p == null ? 'Add a product' : 'Edit product',
      builder: (_) => _ProductForm(product: p),
    );
    if (saved == null) return;
    await _do(
      () => p == null
          ? _api.createVendorProduct(saved)
          : _api.updateVendorProduct('${p['id']}', saved),
      p == null ? 'Product added.' : 'Product saved. It goes back for review.',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    final d = _data;
    if (d == null) return const SkeletonList(count: 3);
    final products = rowsOf(d['products']);
    final status = '${d['status'] ?? 'DRAFT'}';
    final note = '${d['reviewNote'] ?? ''}';
    final max = (d['maxProducts'] as num?)?.toInt() ?? 40;
    final canSend =
        products.isNotEmpty &&
        (status == 'DRAFT' ||
            status == 'CHANGES_REQUESTED' ||
            status == 'REJECTED');
    final (title, message, tone) = switch (status) {
      'APPROVED' => (
        'Product list approved',
        'You can now book and pay for a stall.',
        NoticeTone.success,
      ),
      'SUBMITTED' => (
        'Waiting for review',
        'The organisers are checking your products. We will notify you.',
        NoticeTone.info,
      ),
      'CHANGES_REQUESTED' => (
        'Changes requested',
        note.isEmpty ? 'Update your products and send them again.' : note,
        NoticeTone.warning,
      ),
      'REJECTED' => (
        'Product list not approved',
        note.isEmpty ? 'Contact the expo desk if you have questions.' : note,
        NoticeTone.error,
      ),
      _ => (
        'Add what you will sell',
        'Your product list must be approved before you can pay for a stall.',
        NoticeTone.info,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TabIntro(
          'Products',
          subtitle:
              'What you will sell at the expo. Approval unlocks stall payment.',
        ),
        NoticeCard(
          tone: tone,
          title: title,
          message: message,
          actionLabel: status == 'APPROVED' ? 'Book a stall' : null,
          onAction: status == 'APPROVED' ? () => widget.onOpen('stall') : null,
        ),
        if (d['heldStall'] is Map)
          _heldNotice((d['heldStall'] as Map).cast<String, dynamic>()),
        GroupCard(
          margin: const EdgeInsets.only(bottom: 12),
          children: [
            NavRow(
              icon: Icons.forum_outlined,
              title: 'Expo desk',
              subtitle: 'Messages about your products and stall',
              trailing: intOf(d['unreadMessages']) > 0
                  ? StatusPill(
                      '${intOf(d['unreadMessages'])} new',
                      color: AppTheme.crimsonPrimary,
                    )
                  : null,
              onTap: _openDesk,
            ),
          ],
        ),
        if (d['needsFssai'] == true)
          NoticeCard(
            title: 'FSSAI number needed',
            message: 'Food and drink products need your 14-digit FSSAI number before approval.',
            actionLabel: 'Add FSSAI details',
            onAction: () => widget.onOpen('compliance'),
          ),
        if (products.isEmpty)
          const EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'No products yet',
            message: 'Add each item or group of similar items you will sell.',
          ),
        for (final p in products) _productCard(p),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy || products.length >= max
                    ? null
                    : () => _edit(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add product'),
              ),
            ),
            if (canSend) ...[
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : () => _submit(d),
                  child: const Text('Send for review'),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${products.length} of $max products',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _heldNotice(Json h) {
    final until = DateTime.tryParse('${h['heldUntil'] ?? ''}')?.toLocal();
    return NoticeCard(
      tone: NoticeTone.success,
      title: 'Stall ${h['stallNumber']} is held for you',
      message: [
        '${h['expoZone'] ?? ''}',
        if (until != null) 'until ${DateFormat('d MMM, h:mm a').format(until)}',
        'Pay for it once your products are approved.',
      ].where((e) => e.isNotEmpty).join(' · '),
    );
  }

  Widget _productCard(Json p) {
    final status = '${p['status'] ?? 'PENDING'}';
    final min = p['priceMin'], max = p['priceMax'];
    final price = min == null && max == null
        ? null
        : (min != null && max != null && min != max
              ? '₹$min to ₹$max'
              : '₹${min ?? max}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${p['name'] ?? ''}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: StatusPill(
                    switch (status) {
                      'APPROVED' => 'Approved',
                      'REJECTED' => 'Not approved',
                      _ => 'In review',
                    },
                    color: switch (status) {
                      'APPROVED' => AppTheme.successGreen,
                      'REJECTED' => AppTheme.errorRed,
                      _ => AppTheme.warningOrange,
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                vendorProductKinds[p['kind']] ?? '${p['kind'] ?? ''}',
                ?price,
              ].join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Text(
              '${p['description'] ?? ''}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if ('${p['reviewNote'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'From the organisers: ${p['reviewNote']}',
                style: TextStyle(fontSize: 13, color: AppTheme.warningOrange),
              ),
            ],
            Row(
              children: [
                TextButton(
                  onPressed: _busy ? null : () => _edit(p),
                  child: const Text('Edit'),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await confirmDialog(
                            context,
                            title: 'Remove ${p['name']}?',
                            message: 'It is taken off your product list.',
                            confirm: 'Remove',
                          )) {
                            await _do(
                              () => _api.deleteVendorProduct('${p['id']}'),
                              'Product removed.',
                            );
                          }
                        },
                  child: const Text('Remove'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductForm extends StatefulWidget {
  final Json? product;
  const _ProductForm({this.product});

  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  final _key = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: '${widget.product?['name'] ?? ''}',
  );
  late final _desc = TextEditingController(
    text: '${widget.product?['description'] ?? ''}',
  );
  late final _min = TextEditingController(
    text: '${widget.product?['priceMin'] ?? ''}',
  );
  late final _max = TextEditingController(
    text: '${widget.product?['priceMax'] ?? ''}',
  );
  late String _kind = '${widget.product?['kind'] ?? 'FOOD'}';

  @override
  void dispose() {
    for (final c in [_name, _desc, _min, _max]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _price(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null;
    final n = int.tryParse(t);
    return n == null || n < 0 || n > 1000000
        ? 'Whole rupees, up to 10,00,000'
        : null;
  }

  void _save() {
    if (!_key.currentState!.validate()) return;
    final min = int.tryParse(_min.text.trim()),
        max = int.tryParse(_max.text.trim());
    if (min != null && max != null && max < min) {
      showSnack(
        context,
        'The highest price must not be below the lowest.',
        error: true,
      );
      return;
    }
    Navigator.pop<Json>(context, {
      'name': _name.text.trim(),
      'description': _desc.text.trim(),
      'kind': _kind,
      if (min != null) 'priceMin': min,
      if (max != null) 'priceMax': max,
    });
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _key,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _name,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Product name'),
          validator: (v) =>
              (v ?? '').trim().length < 2 ? 'At least 2 characters' : null,
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _desc,
          maxLength: 600,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Description'),
          validator: (v) =>
              (v ?? '').trim().length < 3 ? 'At least 3 characters' : null,
        ),
        const SizedBox(height: 8),
        LabeledDropdown(
          label: 'Kind',
          value: vendorProductKinds[_kind] ?? 'Other',
          items: vendorProductKinds.values.toList(),
          onChanged: (label) => setState(
            () => _kind = vendorProductKinds.entries
                .firstWhere((e) => e.value == label)
                .key,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _min,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Lowest price ₹ (optional)',
                ),
                validator: _price,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _max,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Highest price ₹ (optional)',
                ),
                validator: _price,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _save, child: const Text('Save product')),
      ],
    ),
  );
}

/// Available stalls this vendor can hold; pops the stall id, or '' to send without one.
class _StallPicker extends StatefulWidget {
  const _StallPicker();

  @override
  State<_StallPicker> createState() => _StallPickerState();
}

class _StallPickerState extends State<_StallPicker> {
  List<Json>? _stalls;
  String? _error;

  @override
  void initState() {
    super.initState();
    ApiClient()
        .getVendorStalls()
        .then((d) {
          final power = (d['vendor'] as Map?)?['electricPowerRequired'] == true;
          final list = rowsOf(d['availableStalls'])
              .where(
                (s) =>
                    s['eligible'] != false &&
                    (!power ||
                        s['powerAvailable'] == true ||
                        s['powerFee'] != null),
              )
              .toList();
          if (mounted) setState(() => _stalls = list);
        })
        .catchError((Object e) {
          if (mounted) setState(() => _error = errorText(e));
        });
  }

  @override
  Widget build(BuildContext context) {
    final stalls = _stalls;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'You can hold a free stall while the organisers check your products, so nobody else takes it.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 10),
        if (_error != null)
          Text(_error!, style: TextStyle(color: AppTheme.errorRed))
        else if (stalls == null)
          const SkeletonList(
            count: 3,
            height: 68,
            padding: EdgeInsets.symmetric(vertical: 8),
          )
        else if (stalls.isEmpty)
          Text(
            'No stalls you can hold right now.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.45,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final s in stalls)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.storefront_outlined),
                    title: Text('Stall ${s['stallNumber']}'),
                    subtitle: Text(
                      [
                        s['expoZone'],
                        s['stallSize'],
                      ].where((e) => e != null && '$e'.isNotEmpty).join(' · '),
                    ),
                    trailing: Text(
                      formatInr((s['total'] ?? s['fee'] ?? 0) as num),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onTap: () => Navigator.pop(context, '${s['id']}'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.pop(context, ''),
          child: const Text('Send without a stall'),
        ),
      ],
    );
  }
}
