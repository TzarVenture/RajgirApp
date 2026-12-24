import 'fixtures.dart';

const _when = '2027-10-01T10:00:00Z';
const _email = 'venkatanarasimharajuvaripeta@example-organisation.com';
const _contact = {'fullName': longName, 'email': _email, 'phone': '9876543210'};

const adminRunner = {
  'id': 'r1',
  'registrationNumber': 'RM27-FULL-000123',
  'fullName': longName,
  'distance': '42.2 KM',
  'bibNumber': 'F-1001',
  'email': _email,
  'phone': '9876543210',
  'tshirtSize': 'XL',
  'netAmount': 2499,
  'paymentStatus': 'CAPTURED',
  'kitCollectedAt': null,
  'createdAt': _when,
};

const adminBooking = {
  'id': 'b1',
  'reference': 'RJT-27-ABCDEF',
  'packageId': 'p1',
  'kind': 'STAY',
  'packageTitle': 'Deluxe room with a view of the Ratnagiri hills',
  'partnerName': 'Nalanda Heritage Residency and Conference Centre',
  'guestName': longName,
  'guestPhone': '9876543210',
  'guestEmail': _email,
  'startDate': '2027-11-19',
  'endDate': '2027-11-22',
  'nights': 3,
  'units': 2,
  'guests': 4,
  'unitPriceInr': 5500,
  'discountPct': 10,
  'totalInr': 29700,
  'status': 'CONFIRMED',
  'paidAt': _when,
  'refundStatus': null,
  'specialRequests': longText,
  'createdAt': _when,
  'payment': {
    'status': 'PAID',
    'amountInr': 29700,
    'paidAt': _when,
    'paymentId': 'pay_ABCDEFGHIJKLMNOP',
  },
};

const _item = {
  'id': 'i1',
  'kind': 'IMAGE',
  'source': 'UPLOAD',
  'url': 'https://example.com/a.jpg',
  'originalName': 'DSC_000123_finish_line_very_long_file_name.jpg',
  'title': null,
  'caption': longText,
  'bibNumbers': ['1001', '1002', '1003'],
  'status': 'PUBLISHED',
  'section': 'RACE_DAY',
  'bytes': 4200000,
  'createdAt': _when,
};

List<Map<String, Object>> _points(int n, String label) => [
  for (var i = 0; i < n; i++)
    {
      'start': '2027-10-01',
      'label': '$label ${i + 1}',
      'revenue': (i * 7919) % 90000,
      'count': i,
      'refunded': i == 3 ? 2499 : 0,
    },
];

/// Answers of the admin endpoints, in the shape of the website's response types.
final adminFixtures = <String, Object>{
  'admin/overview': {
    ...fixtures['admin/overview']! as Map<String, Object>,
    'totalInfluencers': 45,
    'runnersAwaitingRace': 320,
    'categoryBreakdown': [
      {'distance': '42.2 KM', 'count': 1200},
      {'distance': '21.1 KM', 'count': 3400},
    ],
    'tshirtBreakdown': [
      {'size': 'L', 'count': 4000},
      {'size': 'XXL', 'count': 120},
    ],
  },
  'admin/payments/analytics': {
    'range': {
      'key': '30d',
      'from': '2027-09-02',
      'to': '2027-10-01',
      'days': 30,
    },
    'totals': {
      'captured': 123456789,
      'capturedCount': 4321,
      'organiserRevenueExGst': 100000000,
      'gst': 18000000,
      'partnerPassThrough': 5456789,
      'refunded': 249900,
      'refundedCount': 12,
      'refundRatePct': 0.2,
      'pending': 99900,
      'pendingCount': 7,
    },
    'change': {'captured': 12.5, 'refunded': null, 'capturedCount': 4},
    'series': {
      'daily': _points(30, 'Day'),
      'weekly': _points(5, 'Week'),
      'monthly': _points(2, 'Month'),
    },
    'bySource': [
      {'key': 'runner', 'label': 'Runner registrations', 'amount': 100000000},
      {'key': 'stall', 'label': 'Expo stalls', 'amount': 1200000},
    ],
    'byMethod': [
      {'label': 'UPI', 'amount': 90000000, 'share': 73},
    ],
    'byStatus': [
      {'status': 'CAPTURED', 'count': 4321, 'amount': 123456789},
    ],
    'byCategory': [
      {'label': '42.2 KM', 'amount': 50000000, 'count': 1200},
    ],
    'registrations': {
      'count': 4300,
      'net': 100000000,
      'averageNet': 2325,
      'addOns': 120000,
      'discounts': 45000,
      'byCategory': [
        {
          'label': '42.2 KM',
          'title': 'Full Marathon',
          'count': 1200,
          'share': 28,
          'net': 2998800,
        },
      ],
    },
    'stats': {
      'count': 4321,
      'mean': 2325.4,
      'median': 1999,
      'modes': [1999, 2499],
      'modeCount': 800,
      'min': 500,
      'max': 125000,
      'p25': 999,
      'p75': 2499,
      'p90': 2999,
      'stdDev': 1200.5,
    },
  },
  'runners': {
    'total': 2,
    'count': 2,
    'runners': [
      adminRunner,
      {
        ...adminRunner,
        'registrationNumber': 'RM27-HM-000124',
        'bibNumber': null,
        'kitCollectedAt': _when,
        'kitCollectedBy': 'Rohan',
      },
    ],
  },
  'incidents': [
    {
      'id': 'x1',
      'type': 'MEDICAL',
      'severity': 'CRITICAL',
      'isSos': true,
      'location': 'Ratnagiri Base Station, near the ropeway entrance',
      'runnerBib': 'F-1001',
      'description': longText,
      'status': 'OPEN',
      'createdAt': _when,
      'volunteer': {..._contact, 'assignedStation': 'Hydration station 4'},
    },
  ],
  'volunteers': {
    'total': 1,
    'count': 1,
    'volunteers': [
      {
        'id': 'v1',
        ..._contact,
        'tShirtSize': 'M',
        'rolePreference': 'Hydration Station Marshal',
        'availability': ['Friday', 'Saturday', 'Sunday'],
        'status': 'approved',
        'assignedRole': 'Station lead',
        'assignedStation': 'Hydration station 4, Jarasandha Akhara road',
        'reappealCount': 1,
        'reappealReason': longText,
        'dutyStatus': 'OFF_DUTY',
        'submittedAt': _when,
      },
    ],
  },
  'influencers': {
    'total': 1,
    'count': 1,
    'influencers': [
      {
        'id': 'c1',
        ..._contact,
        'stageName': 'RunWithVenkata',
        'primaryPlatform': 'Instagram',
        'followerCount': '50K to 100K',
        'status': 'pending',
        'profileUrl': 'https://www.instagram.com/runwithvenkatanarasimha',
      },
    ],
  },
  'admin/permissions': [
    {
      'id': 'm1',
      'designation': 'Race operations manager',
      'isActive': true,
      'canManageRunners': true,
      'canAllotBibs': true,
      'user': {'firstName': 'Asha', 'lastName': 'Kumari', 'email': _email},
    },
  ],
  'admin/stall-orders': [
    {
      'id': 'so1',
      'receipt': 'RJM-STALL-000123',
      'stallNumber': 'A-12',
      'businessName': 'Magadh Street Food and Traditional Sweets Company',
      'payerEmail': _email,
      'amount': 5900,
      'gstAmount': 900,
      'status': 'REFUND_DUE',
      'providerPaymentId': 'pay_ABCDEFGHIJKLMNOP',
      'method': 'upi',
      'failureReason': 'The stall was sold while the payment was being made.',
      'paidAt': _when,
      'createdAt': _when,
    },
  ],
  'admin/tourism/bookings': [
    adminBooking,
    {
      ...adminBooking,
      'id': 'b2',
      'status': 'CANCELLED',
      'refundStatus': 'DUE',
      'cancelledBy': 'PARTNER',
      'cancelReason': longText,
    },
  ],
  'admin/tourism/partners': [
    {
      'id': 'tp1',
      'businessName': 'Nalanda Heritage Residency and Conference Centre',
      'serviceType': 'Hotel or resort',
      'location': 'Near Rajgir Ropeway, Ratnagiri Hills',
      'distanceKm': 2.4,
      'packageCount': 3,
      'bookingCount': 14,
      'contactName': longName,
      'contactEmail': _email,
      'accountSuspended': false,
      'verification': {
        'state': 'REQUESTED',
        'requestedAt': _when,
        'note': null,
        'documents': [
          {'id': 'd1', 'docType': 'GST_CERTIFICATE', 'uploadedAt': _when},
        ],
      },
    },
  ],
  'admin/tourism/reviews': [
    {
      'id': 'rv1',
      'rating': 2,
      'authorName': longName,
      'comment': longText,
      'partnerReply': longText,
      'packageTitle': 'Deluxe room',
      'partnerName': 'Nalanda Heritage Residency',
      'bookingReference': 'RJT-27-ABCDEF',
      'hidden': false,
      'createdAt': _when,
    },
  ],
  'admin/content/results/races': [
    {
      'id': 'race1',
      'distance': '42.2 KM',
      'title': 'Full Marathon',
      'paidRunners': 1200,
      'results': {
        'total': 1100,
        'finished': 1000,
        'dnf': 60,
        'dns': 30,
        'dsq': 10,
      },
      'release': {'status': 'DRAFT', 'publishedAt': null, 'note': null},
    },
  ],
  'admin/content/results/races/race1': {
    'total': 1,
    'page': 1,
    'pageSize': 50,
    'results': [
      {
        'id': 'res1',
        'registrationNumber': 'RM27-FULL-000123',
        'bibNumber': 'F-1001',
        'name': longName,
        'status': 'FINISHED',
        'gunTimeSeconds': 12345,
        'netTimeSeconds': 12300,
        'overallRank': 12,
        'genderRank': 10,
        'categoryRank': 3,
        'ageCategory': '30 to 34',
      },
    ],
  },
  'admin/content/albums': [
    {
      'id': 'a1',
      'slug': 'finish-line',
      'title': 'Finish line photos of the full and half marathon',
      'description': longText,
      'section': 'RACE_DAY',
      'raceCategoryId': 'removed-race',
      'raceCategory': {'id': 'removed-race', 'distance': '42.2 KM'},
      'eventDate': '2027-11-21',
      'status': 'DRAFT',
      'itemCount': 250,
      'coverUrl': null,
    },
  ],
  'admin/content/albums/a1': {
    'id': 'a1',
    'title': 'Finish line',
    'coverItemId': 'i1',
    'items': [
      _item,
      {..._item, 'id': 'i2', 'bibNumbers': <String>[], 'status': 'HIDDEN'},
    ],
  },
  'admin/content/videos': [
    {
      ..._item,
      'id': 'vd1',
      'kind': 'VIDEO',
      'title': 'Race film',
      'embedProvider': 'YOUTUBE',
      'section': 'EVENT',
    },
  ],
  'admin/content/community': [
    {..._item, 'id': 'cp1', 'title': 'Sunrise run', 'creatorHandle': '@run'},
  ],
  'admin/content/press-kit': [
    {..._item, 'id': 'pk1', 'kind': 'DOCUMENT', 'title': 'Fact sheet'},
  ],
  'admin/content/press': [
    {
      'id': 'pr1',
      'slug': 'registrations-open',
      'title': 'Registrations open for the Rajgir Marathon in November',
      'summary': longText,
      'status': 'PUBLISHED',
      'publishedAt': '2099-01-01T04:30:00Z',
      'attachmentName': 'release.pdf',
      'updatedByEmail': _email,
    },
  ],
  'admin/cms': [
    {
      'slug': 'home-notice',
      'title': 'Notice on the home page',
      'section': 'HOMEPAGE',
      'content': longText,
      'isPublished': true,
      'updatedAt': _when,
    },
  ],
};
