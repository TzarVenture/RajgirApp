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
