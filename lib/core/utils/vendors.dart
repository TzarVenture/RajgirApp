/// Expo vendor rules, shared by the registration form, the vendor portal and the compliance card.
/// The server enforces them (backend/src/common/constants/vendors.ts); the words match the website.
library;

const otherVendorCategory = 'Other';

/// Value the server stores, and the label people see.
const vendorCategories = [
  ('Running Apparel & Shoes', 'Running Apparel & Footwear'),
  ('Sports Nutrition & Energy', 'Sports Nutrition, Supplements & Bars'),
  ('Healthy Food & Refreshments', 'Healthy Food, Salads & Juices'),
  ('Street Food & Snacks', 'Street Food & Local Snacks (Litti-Chokha etc.)'),
  ('Beverages, Tea & Coffee', 'Beverages, Tea, Coffee & Hydration'),
  ('Sports Tech & Wearables', 'Sports Tech, GPS Watches & Audio'),
  ('Physiotherapy & Recovery', 'Physiotherapy, Massage & Taping'),
  ('Health, Fitness & Wellness', 'Health, Fitness, Yoga & Wellness'),
  ('Bihar Handicrafts & Souvenirs', 'Local Heritage, Silk & Handicrafts'),
  ('Books, Art & Photography', 'Books, Art & Photography'),
  ('Travel, Hotels & Tourism', 'Travel, Hotels & Tourism'),
  ('Banking, Insurance & Finance', 'Banking, Insurance & Finance'),
  ('NGO & Social Cause', 'NGO & Social Cause'),
  (otherVendorCategory, 'Other (tell us what you sell)'),
];

const vendorStallSizes = [
  ('Standard Expo Stall (3x3m)', 'Standard Expo Stall (3m × 3m)'),
  ('Double Premium Stall (6x3m)', 'Double Premium Stall (6m × 3m)'),
  ('Outdoor Food Kiosk Space', 'Outdoor Food Kiosk / Truck Bay'),
];

const _foodCategories = {
  'Sports Nutrition & Energy',
  'Healthy Food & Refreshments',
  'Street Food & Snacks',
  'Beverages, Tea & Coffee',
};

/// Food and drink vendors need an FSSAI number.
bool isFoodVendor(Object? category, Object? size) =>
    _foodCategories.contains(category) || size == 'Outdoor Food Kiosk Space';

String vendorCategoryLabel(Object? category, [Object? other]) {
  if (category == otherVendorCategory) {
    return '${other ?? ''}'.isEmpty ? 'Other' : 'Other: $other';
  }
  for (final (value, label) in vendorCategories) {
    if (value == category) return label;
  }
  return '${category ?? ''}';
}

const vendorStatusLabels = {
  'pending': 'Pending approval',
  'approved': 'Approved: book a stall',
  'stall_allocated': 'Stall allocated',
  'rejected': 'Not approved',
};

/// Expo days as the website shows them, until the organisers publish the exhibitor handbook.
const expoVenue = 'Kund Ground, Rajgir';
const expoDays = [
  'Fri, 19 Nov 2027, 10:00 AM to 8:00 PM',
  'Sat, 20 Nov 2027, 10:00 AM to 6:00 PM',
];
const defaultMoveIn = '18 Nov 2027, 10:00 AM to 6:00 PM';
