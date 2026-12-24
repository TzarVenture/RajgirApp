import 'package:intl/intl.dart';

/// Words, formats and the price preview for the tourism marketplace. The server decides the real
/// price and availability; this mirrors the website (frontend/src/lib/tourismPackages.ts).

typedef Json = Map<String, dynamic>;

const tourismKinds = {
  'STAY': 'Stays',
  'PACKAGE': 'Stay packages',
  'TRANSPORT': 'Transport',
  'TOUR': 'Guided tours',
  'OTHER': 'Other',
};

const tourismAmenities = {
  'AC': 'AC',
  'WIFI': 'Wi-Fi',
  'BREAKFAST': 'Breakfast',
  'PARKING': 'Parking',
  'HOT_WATER': 'Hot water',
  'POWER_BACKUP': 'Power backup',
  'RESTAURANT': 'Restaurant',
  'ROOM_SERVICE': 'Room service',
  'TV': 'TV',
  'LIFT': 'Lift',
  'WHEELCHAIR_ACCESS': 'Wheelchair access',
  'LAUNDRY': 'Laundry',
  'AIRPORT_PICKUP': 'Airport / station pickup',
  'RACE_SHUTTLE': 'Race-morning shuttle',
  'EARLY_BREAKFAST': 'Early race-day breakfast',
  'LATE_CHECKOUT': 'Late check-out',
};

const partnerDocTypes = {
  'GST': 'GST certificate',
  'TRADE_LICENCE': 'Trade licence',
  'HOTEL_REGISTRATION': 'Hotel / tourism registration',
  'ID_PROOF': 'Owner ID proof',
  'FIRE_NOC': 'Fire safety NOC',
  'OTHER': 'Other document',
};

const packageStatusLabels = {
  'DRAFT': 'Draft',
  'PENDING': 'In review',
  'APPROVED': 'Live',
  'REJECTED': 'Changes needed',
  'HIDDEN': 'Hidden by organisers',
};

const bookingStatusLabels = {
  'REQUESTED': 'Waiting for partner',
  'AWAITING_PAYMENT': 'Accepted: pay now',
  'CONFIRMED': 'Confirmed',
  'CHECKED_IN': 'Checked in',
  'NO_SHOW': 'No-show',
  'DECLINED': 'Declined',
  'CANCELLED': 'Cancelled',
  'EXPIRED': 'Expired',
};

const openBookingStatuses = {
  'REQUESTED',
  'AWAITING_PAYMENT',
  'CONFIRMED',
  'CHECKED_IN',
};

/// What the guest should know or do next.
String guestNextStep(String status) => switch (status) {
  'REQUESTED' => 'The partner will accept or decline your request. Nothing has been charged.',
  'AWAITING_PAYMENT' =>
    'The partner accepted. Pay before the deadline to confirm your booking.',
  'CONFIRMED' => 'You are booked. Show your booking reference on arrival.',
  'CHECKED_IN' => 'Enjoy your stay in Rajgir.',
  'DECLINED' => 'The partner could not take this booking. Nothing was charged. Try other dates or another stay.',
  'EXPIRED' => 'This request expired. Nothing was charged unless shown below.',
  'CANCELLED' => 'This booking was cancelled.',
  'NO_SHOW' => 'Marked as a no-show by the partner.',
  _ => '',
};

final _inr = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

String formatInr(num amount) => _inr.format(amount);

/// 'YYYY-MM-DD' as a UTC day, so it is never shifted by the phone's time zone.
DateTime? parseDay(Object? day) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch('${day ?? ''}');
  return m == null
      ? null
      : DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String formatDay(Object? day) {
  final d = parseDay(day);
  return d == null ? '${day ?? ''}' : DateFormat('EEE, d MMM yyyy').format(d);
}

/// An instant in India time, e.g. '18 Nov 2027, 2:30 PM'.
String formatInstant(Object? iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  return d == null
      ? ''
      : DateFormat('d MMM yyyy, h:mm a')
            .format(d.toUtc().add(const Duration(hours: 5, minutes: 30)));
}

int _int(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

String _plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';

String bookingDates(Json b) {
  final nights = _int(b['nights']);
  final range = b['kind'] == 'STAY' || (b['kind'] == 'PACKAGE' && nights > 0);
  return range
      ? '${formatDay(b['startDate'])} to ${formatDay(b['endDate'])} (${_plural(nights, 'night')})'
      : formatDay(b['startDate']);
}

/// '4.5 (12 reviews)', or '' without ratings.
String ratingLine(Object? rating) {
  if (rating is! Map || rating['average'] is! num) return '';
  final count = _int(rating['count']);
  return count == 0
      ? ''
      : '${(rating['average'] as num).toStringAsFixed(1)} (${_plural(count, 'review')})';
}

/// Same rule as the server: ten digits, with an optional 0 or 91 in front.
bool isIndianMobile(String text) =>
    RegExp(r'^(91|0)?\d{10}$').hasMatch(text.replaceAll(RegExp(r'\D'), ''));

/// 'YYYY-MM-DD' of today in India.
String todayInIndia() =>
    dayKey(DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30)));

/// '2 rooms', '1 person', '3 seats'.
String bookedUnits(Json b) {
  final n = _int(b['units'], 1);
  return b['kind'] == 'PACKAGE'
      ? (n == 1 ? '1 person' : '$n people')
      : _plural(n, b['kind'] == 'STAY' ? 'room' : 'seat');
}

/// A guest may cancel a request, an accepted booking, or a paid one that has not started.
bool canGuestCancel(Json b) => switch (b['status']) {
  'REQUESTED' || 'AWAITING_PAYMENT' => true,
  'CONFIRMED' => '${b['startDate'] ?? ''}'.compareTo(todayInIndia()) > 0,
  _ => false,
};

typedef Facts = List<(String, String)>;

Facts _given(List<(String, Object?)> rows) => [
  for (final (label, value) in rows)
    if (value != null && '$value'.trim().isNotEmpty) (label, '$value'),
];

/// What a hotel or operator asks for on arrival.
Facts voucherFacts(Json b) {
  final contact = (b['partnerContact'] as Map?) ?? const {};
  final stay = b['kind'] == 'STAY';
  return _given([
    ('Status', bookingStatusLabels[b['status']]),
    ('Guest', b['guestName']),
    ('Mobile', b['guestPhone']),
    ('Email', b['guestEmail']),
    if (stay) ('Guests', b['guests']),
    ('Booking', b['packageTitle']),
    (stay ? 'Check-in and check-out' : 'Date', bookingDates(b)),
    ('Quantity', bookedUnits(b)),
    ('Total', formatInr((b['totalInr'] as num?) ?? 0)),
    ('Partner', b['partnerName']),
    ('Address', b['location']),
    ('Partner phone', contact['phone']),
    ('Partner email', contact['email']),
    ('Special requests', b['specialRequests']),
    ('Cancellation policy', b['cancellationPolicy']),
  ]);
}

/// The payment of a booking; empty when nothing was paid online.
Facts receiptFacts(Json b) {
  final pay = b['payment'];
  if (pay is! Map) return const [];
  final unit = _int(b['unitPriceInr']);
  final nights = _int(b['nights']);
  final stay = b['kind'] == 'STAY';
  final subtotal = unit * _int(b['units'], 1) * (stay ? nights : 1);
  final discount = subtotal - _int(b['totalInr']);
  return _given([
    ('Receipt no.', pay['receipt'] ?? b['reference']),
    ('Received from', b['guestName']),
    (
      'For',
      [
        b['packageTitle'],
        b['partnerName'],
        'Ref ${b['reference']}',
      ].where((v) => v != null).join(', '),
    ),
    if (unit > 0)
      (
        'Price',
        '${formatInr(subtotal)} (${formatInr(unit)} x ${bookedUnits(b)}${stay ? ' x ${_plural(nights, 'night')}' : ''})',
      ),
    if (unit > 0 && discount > 0)
      (
        'Runner discount (${_int(b['discountPct'])}%)',
        '-${formatInr(discount)}',
      ),
    ('Amount paid', formatInr((pay['amountInr'] as num?) ?? 0)),
    ('Paid on', formatInstant(pay['paidAt'])),
    (
      'Payment method',
      '${pay['method'] ?? ''}'.isEmpty
          ? 'Online (Razorpay)'
          : '${pay['method']}'.toUpperCase(),
    ),
    ('Payment ID', pay['paymentId']),
    if (pay['status'] == 'REFUNDED')
      (
        'Refund',
        'Refunded${pay['refundedAt'] == null ? '' : ' on ${formatInstant(pay['refundedAt'])}'}${pay['refundReference'] == null ? '' : ' (ref ${pay['refundReference']})'}',
      )
    else if (pay['status'] == 'REFUND_DUE')
      ('Refund', 'In progress. ${pay['note'] ?? ''}'.trim()),
  ]);
}

/// Places left per day, or null when the server did not send them.
Map<String, int>? _placesByDay(Json pkg) {
  final rows = pkg['availability'];
  return rows is! List
      ? null
      : {
          for (final a in rows)
            if (a is Map) '${a['date']}': _int(a['remaining']),
        };
}

/// Fewest places left on the [days] days from [start]; null when unknown.
int? placesLeft(Json pkg, DateTime start, int days) {
  final left = _placesByDay(pkg);
  if (left == null) return null;
  var least = 1 << 30;
  for (var i = 0; i < days; i++) {
    final n = left[dayKey(start.add(Duration(days: i)))] ?? 0;
    if (n < least) least = n;
  }
  return least;
}

/// Days a booking always covers from its first day.
int shortestSpan(Json pkg) => switch (pkg['kind']) {
  'STAY' => _int(pkg['minNights'], 1),
  'PACKAGE' =>
    _int(pkg['durationNights']) < 1 ? 1 : _int(pkg['durationNights']),
  _ => 1,
};

/// Days a booking can start on, in order; null when the server did not send the places left.
List<DateTime>? freeStartDays(Json pkg) {
  final left = _placesByDay(pkg);
  if (left == null) return null;
  final span = shortestSpan(pkg);
  return [
    for (final key in left.keys)
      if (parseDay(key) case final day?)
        if (placesLeft(pkg, day, span)! > 0) day,
  ]..sort();
}

/// 'about 2.4 km from the start line', the partner's own words, or ''.
String startLineDistance(Object? partner) {
  if (partner is! Map) return '';
  final km = partner['distanceKm'];
  if (km is num) return 'about ${km.toStringAsFixed(1)} km from the start line';
  final own = '${partner['distanceFromStartLine'] ?? ''}'.trim();
  return own.isEmpty ? '' : '$own from the start line';
}

class PriceEstimate {
  final int nights;
  final int subtotal;
  final int discount;

  /// Why the selection cannot be booked, in plain words (null when fine).
  final String? problem;

  const PriceEstimate({
    required this.nights,
    required this.subtotal,
    required this.discount,
    this.problem,
  });

  int get total => subtotal - discount;
}

/// Live price preview of the booking form. Same rules as the server.
PriceEstimate estimatePrice(
  Json pkg, {
  DateTime? start,
  DateTime? end,
  required int units,
  int? guests,
  bool runnerDiscount = false,
}) {
  final kind = pkg['kind'];
  final price = _int(pkg['priceInr']);
  var nights = 0;
  String? problem;
  var lastNight = start;

  if (start == null) {
    problem = kind == 'STAY' ? 'Choose your dates.' : 'Choose a date.';
  } else if (kind == 'STAY') {
    final min = _int(pkg['minNights'], 1);
    final max = _int(pkg['maxNights'], 30);
    final sleeps = units * _int(pkg['maxGuestsPerUnit'], 1);
    nights = end == null ? 0 : end.difference(start).inDays;
    lastNight = end?.subtract(const Duration(days: 1)) ?? start;
    if (nights < 1) {
      problem = 'Choose a check-out date after check-in.';
    } else if (nights < min) {
      problem = 'Minimum stay is ${_plural(min, 'night')}.';
    } else if (nights > max) {
      problem = 'Maximum stay is ${_plural(max, 'night')}.';
    } else if ((guests ?? units) > sleeps) {
      problem =
          '${_plural(units, 'room')} sleep${units == 1 ? 's' : ''} at most $sleeps.';
    }
  } else if (kind == 'PACKAGE') {
    nights = _int(pkg['durationNights']);
    lastNight = start.add(Duration(days: nights > 1 ? nights - 1 : 0));
  }

  final from = parseDay(pkg['availableFrom']);
  final to = parseDay(pkg['availableTo']);
  if (problem == null &&
      ((from != null && start!.isBefore(from)) ||
          (to != null && lastNight!.isAfter(to)))) {
    problem =
        'Available ${formatDay(pkg['availableFrom'])} to ${formatDay(pkg['availableTo'])}.';
  }
  if (problem == null && start != null) {
    final left = <String, int>{
      for (final a in (pkg['availability'] as List?) ?? const [])
        if (a is Map) '${a['date']}': _int(a['remaining']),
    };
    for (
      var d = start;
      !d.isAfter(lastNight!);
      d = d.add(const Duration(days: 1))
    ) {
      final n = left[dayKey(d)];
      if (n != null && n < units) {
        problem = n == 0
            ? 'Sold out on ${formatDay(dayKey(d))}.'
            : 'Only $n left on ${formatDay(dayKey(d))}.';
        break;
      }
    }
  }

  final subtotal = price * units * (kind == 'STAY' ? nights.clamp(0, 365) : 1);
  final pct = runnerDiscount ? _int(pkg['runnerDiscountPct']) : 0;
  return PriceEstimate(
    nights: nights,
    subtotal: subtotal,
    discount: (subtotal * pct / 100).round(),
    problem: problem,
  );
}

const tourismSorts = {
  'recommended': 'Recommended',
  'price-asc': 'Price: low to high',
  'price-desc': 'Price: high to low',
  'distance': 'Nearest to the start line',
  'rating': 'Best rated',
};

class TourismFilters {
  final String? kind;
  final int? maxPrice;
  final int? maxDistanceKm;
  final Set<String> amenities;
  final String sort;

  /// 'YYYY-MM-DD' the offer must be available on.
  final String? date;

  const TourismFilters({
    this.date,
    this.kind,
    this.maxPrice,
    this.maxDistanceKm,
    this.amenities = const {},
    this.sort = 'recommended',
  });

  TourismFilters withKind(String? kind) => TourismFilters(
    kind: kind,
    date: date,
    maxPrice: maxPrice,
    maxDistanceKm: maxDistanceKm,
    amenities: amenities,
    sort: sort,
  );

  /// Filters set in the sheet (the kind has its own chips).
  int get activeCount =>
      (maxPrice == null ? 0 : 1) +
      (maxDistanceKm == null ? 0 : 1) +
      amenities.length +
      (date == null ? 0 : 1) +
      (sort == 'recommended' ? 0 : 1);
}

List<Json> filterPackages(List<Json> rows, TourismFilters f) {
  double? distance(Json p) =>
      ((p['partner'] as Map?)?['distanceKm'] as num?)?.toDouble();
  Set<Object?> facilities(Json p) => {
    ...?(p['amenities'] as List?),
    ...?((p['partner'] as Map?)?['amenities'] as List?),
  };
  num rating(Json p, String key) => ((p['rating'] as Map?)?[key] as num?) ?? 0;
  int byPrice(Json a, Json b) =>
      _int(a['priceInr']).compareTo(_int(b['priceInr']));

  final out = rows.where((p) {
    if (f.kind != null && p['kind'] != f.kind) return false;
    if (f.maxPrice != null && _int(p['priceInr']) > f.maxPrice!) return false;
    if (f.maxDistanceKm != null &&
        (distance(p) ?? double.infinity) > f.maxDistanceKm!) {
      return false;
    }
    final date = f.date;
    if (date != null &&
        (date.compareTo('${p['availableFrom']}') < 0 ||
            date.compareTo('${p['availableTo']}') > 0)) {
      return false;
    }
    return facilities(p).containsAll(f.amenities);
  }).toList();

  int compare(Json a, Json b) {
    switch (f.sort) {
      case 'price-asc':
        return byPrice(a, b);
      case 'price-desc':
        return byPrice(b, a);
      case 'distance':
        final d = (distance(a) ?? double.infinity).compareTo(
          distance(b) ?? double.infinity,
        );
        return d != 0 ? d : byPrice(a, b);
      case 'rating':
        final r = rating(b, 'average').compareTo(rating(a, 'average'));
        return r != 0 ? r : rating(b, 'count').compareTo(rating(a, 'count'));
      default:
        final x =
            (b['featured'] == true ? 1 : 0) - (a['featured'] == true ? 1 : 0);
        return x != 0 ? x : byPrice(a, b);
    }
  }

  return out..sort(compare);
}
