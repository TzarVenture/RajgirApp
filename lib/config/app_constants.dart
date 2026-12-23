/// Rajgir Marathon Digital Platform - App Constants
/// Directly synced with backend definitions (backend/src/common/constants/event.ts
/// & backend/src/modules/runners/pricing.ts)
class AppConstants {
  // Default Backend URL:
  // On real Android devices / Play Store production: https://api.rajgir.org/api/v1
  // On local Android emulator: http://10.0.2.2:4000/api/v1
  // On Windows/Desktop/Web: http://localhost:4000/api/v1
  static const String defaultApiUrl = 'https://api.rajgir.org/api/v1';
  static const String localApiUrl = 'http://10.0.2.2:4000/api/v1';
  static const String desktopApiUrl = 'http://localhost:4000/api/v1';

  static const String appTitle = 'Rajgir Marathon';
  static const String brandSlogan = 'Run Through History';
  static const String raceDate = '2027-11-21';

  // Timed Distances
  static const List<String> timedDistances = ['42.2 KM', '21.1 KM', '10 KM'];

  // Blood Groups
  static const List<String> bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  ];

  // T-Shirt Sizes
  static const List<String> tshirtSizes = [
    'XS',
    'S',
    'M',
    'L',
    'XL',
    'XXL',
    '3XL',
  ];

  // Incident Types for Volunteers & Marshals
  static const List<String> incidentTypes = [
    'MEDICAL',
    'SECURITY',
    'LOST_PERSON',
    'COURSE_HAZARD',
    'HYDRATION',
    'CROWD',
    'OTHER',
  ];

  // Incident Severities
  static const List<String> incidentSeverities = [
    'LOW',
    'MEDIUM',
    'HIGH',
    'CRITICAL',
  ];

  // Volunteer Role Preferences
  static const List<String> volunteerRolePreferences = [
    'Hydration Station Marshal',
    'Route & Direction Guide',
    'Medical & First-Aid Support',
    'Baggage & Expo Kit Distribution',
    'Start & Finish Line Logistics',
    'Crowd & Cheering Zone',
  ];

  // Volunteer Availability Slots
  static const List<String> volunteerAvailabilitySlots = [
    'Pre-Event Expo (Day -2)',
    'Pre-Event Setup (Day -1)',
    'Race Day Morning (04:00 - 12:00)',
    'Post-Race Teardown (12:00 - 18:00)',
  ];

  // Influencer Platforms
  static const List<String> socialPlatforms = [
    'Instagram',
    'YouTube',
    'X (Twitter)',
    'Strava',
    'Facebook',
    'LinkedIn',
  ];
}
