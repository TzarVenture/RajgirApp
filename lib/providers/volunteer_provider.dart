import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/errors/api_exception.dart';
import '../models/volunteer_model.dart';

enum VolunteerState { initial, loading, loaded, error }

class VolunteerProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  VolunteerState _state = VolunteerState.initial;
  ApiVolunteerDashboard? _dashboard;
  List<ApiIncident> _incidents = [];
  String? _errorMessage;

  VolunteerState get state => _state;
  ApiVolunteerDashboard? get dashboard => _dashboard;
  List<ApiIncident> get incidents => _incidents;
  String? get errorMessage => _errorMessage;

  ApiVolunteer? get volunteer => _dashboard?.volunteer;
  bool get isCheckedIn =>
      _dashboard != null &&
      _dashboard!.attendance.isNotEmpty &&
      _dashboard!.attendance.any((a) => a.checkOutAt == null);

  Future<void> fetchDashboard() async {
    _state = VolunteerState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _dashboard = await _api.getVolunteerMe();
      if (_dashboard != null) {
        _incidents = _dashboard!.incidents;
      }
      _state = VolunteerState.loaded;
      _errorMessage = null;
    } on ApiException catch (e) {
      _state = VolunteerState.error;
      _errorMessage = e.message;
    } catch (_) {
      _state = VolunteerState.error;
      _errorMessage = 'Failed to load volunteer records.';
    } finally {
      notifyListeners();
    }
  }

  Future<bool> registerVolunteer({
    required String fullName,
    required String email,
    required String phone,
    required String tShirtSize,
    required String emergencyContactName,
    required String emergencyContactPhone,
    required List<String> availability,
    required String rolePreference,
    String? languagesSpoken,
    String? dietaryRestrictions,
    bool? medicalCertification,
  }) async {
    _state = VolunteerState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      await _api.registerVolunteer({
        'tShirtSize': tShirtSize.trim(),
        'emergencyContactName': emergencyContactName.trim(),
        'emergencyContactPhone': emergencyContactPhone.trim(),
        'availability': availability,
        'rolePreference': rolePreference.trim(),
        if (languagesSpoken != null && languagesSpoken.isNotEmpty)
          'languagesSpoken': languagesSpoken.trim(),
        if (dietaryRestrictions != null && dietaryRestrictions.isNotEmpty)
          'dietaryRestrictions': dietaryRestrictions.trim(),
        if (medicalCertification != null)
          'medicalCertification': medicalCertification,
        'waiverAgreed': true,
      });

      await fetchDashboard();
      return true;
    } on ApiException catch (e) {
      _state = VolunteerState.error;
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _state = VolunteerState.error;
      _errorMessage = 'Failed to submit volunteer application.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> checkIn({double? latitude, double? longitude}) async {
    try {
      await _api.volunteerCheckIn(latitude: latitude, longitude: longitude);
      await fetchDashboard();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> checkOut() async {
    try {
      await _api.volunteerCheckOut();
      await fetchDashboard();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setDutyStatus(String status) async {
    try {
      await _api.setVolunteerDutyStatus(status);
      await fetchDashboard();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> toggleChecklistItem(String itemId, bool done) async {
    try {
      await _api.updateVolunteerChecklist(itemId, done);
      await fetchDashboard();
    } catch (_) {}
  }

  Future<bool> reportIncident({
    required String type,
    required String severity,
    bool isSos = false,
    required String location,
    String? runnerBib,
    required String description,
  }) async {
    try {
      await _api.reportVolunteerIncident({
        'type': type,
        'severity': severity,
        'isSos': isSos,
        'location': location,
        if (runnerBib != null && runnerBib.isNotEmpty) 'runnerBib': runnerBib,
        'description': description,
      });
      await fetchDashboard();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      return false;
    }
  }
}
