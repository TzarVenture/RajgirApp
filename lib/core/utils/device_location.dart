import 'package:geolocator/geolocator.dart';

/// Where the phone is, or null when that is refused, switched off or takes longer than [limit].
/// Never throws: an alert or a check-in goes out without a position rather than not at all.
Future<({double latitude, double longitude})?> currentPosition([
  Duration limit = const Duration(seconds: 5),
]) async {
  try {
    return await _locate().timeout(limit);
  } catch (_) {
    return null;
  }
}

Future<({double latitude, double longitude})?> _locate() async {
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    return null;
  }
  final p = await Geolocator.getCurrentPosition();
  return (latitude: p.latitude, longitude: p.longitude);
}

/// Like [currentPosition], with the fix's accuracy in metres (for race-day check-in).
Future<({double latitude, double longitude, double accuracy})?> currentFix([
  Duration limit = const Duration(seconds: 12),
]) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    final p = await Geolocator.getCurrentPosition().timeout(limit);
    return (latitude: p.latitude, longitude: p.longitude, accuracy: p.accuracy);
  } catch (_) {
    return null;
  }
}
