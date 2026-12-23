import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/errors/api_exception.dart';
import '../models/runner_model.dart';

enum RunnerState { initial, loading, loaded, error }

class RunnerProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  RunnerState _state = RunnerState.initial;
  RunnerRegistration? _registration;
  String? _errorMessage;

  // Registration Wizard State
  String _selectedDistance = '21.1 KM';
  final List<String> _selectedAddons = [];
  String? _appliedCoupon;
  late PriceQuote _currentQuote;

  RunnerState get state => _state;
  RunnerRegistration? get registration => _registration;
  String? get errorMessage => _errorMessage;
  String get selectedDistance => _selectedDistance;
  List<String> get selectedAddons => _selectedAddons;
  String? get appliedCoupon => _appliedCoupon;
  PriceQuote get currentQuote => _currentQuote;

  RunnerProvider() {
    _recalculateQuote();
  }

  void _recalculateQuote() {
    _currentQuote = PriceQuote.calculate(
      _selectedDistance,
      selectedAddonIds: _selectedAddons,
      couponCode: _appliedCoupon,
    );
    notifyListeners();
  }

  void selectDistance(String distance) {
    _selectedDistance = distance;
    _recalculateQuote();
  }

  void toggleAddon(String addonId) {
    if (_selectedAddons.contains(addonId)) {
      _selectedAddons.remove(addonId);
    } else {
      _selectedAddons.add(addonId);
    }
    _recalculateQuote();
  }

  void applyCoupon(String coupon) {
    _appliedCoupon = coupon.trim().toUpperCase();
    _recalculateQuote();
  }

  void clearCoupon() {
    _appliedCoupon = null;
    _recalculateQuote();
  }

  Future<void> fetchMyRegistration() async {
    _state = RunnerState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _registration = await _api.getRunnerMe();
      _state = RunnerState.loaded;
      _errorMessage = null;
    } on ApiException catch (e) {
      _state = RunnerState.error;
      _errorMessage = e.message;
    } catch (_) {
      _state = RunnerState.error;
      _errorMessage = 'Failed to load runner registration details.';
    } finally {
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> submitRegistration({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String dateOfBirth,
    required String gender,
    required String bibName,
    required String bloodGroup,
    required String tshirtSize,
    required String emergencyName,
    required String emergencyRelation,
    required String emergencyPhone,
    String? medicalNotes,
    required String city,
    required String state,
    required String pincode,
    String? runningClub,
    String? estimatedFinishTime,
  }) async {
    _state = RunnerState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final payload = {
        'categoryDistance': _selectedDistance,
        'dateOfBirth': dateOfBirth.trim(),
        'gender': gender.trim(),
        'bibName': bibName.trim().toUpperCase(),
        'bloodGroup': bloodGroup.trim(),
        'tshirtSize': tshirtSize.trim(),
        'emergencyName': emergencyName.trim(),
        'emergencyRelation': emergencyRelation.trim(),
        'emergencyPhone': emergencyPhone.trim(),
        if (medicalNotes != null && medicalNotes.isNotEmpty)
          'medicalNotes': medicalNotes.trim(),
        'city': city.trim(),
        'state': state.trim(),
        'pincode': pincode.trim(),
        'country': 'India',
        if (runningClub != null && runningClub.isNotEmpty)
          'runningClub': runningClub.trim(),
        if (estimatedFinishTime != null && estimatedFinishTime.isNotEmpty)
          'estimatedFinishTime': estimatedFinishTime.trim(),
        'selectedAddons': _selectedAddons,
        if (_appliedCoupon != null) 'couponCode': _appliedCoupon,
        'waiverAgreed': true,
      };

      final result = await _api.registerRunner(payload);
      await fetchMyRegistration();
      return result;
    } on ApiException catch (e) {
      _state = RunnerState.error;
      _errorMessage = e.message;
      notifyListeners();
      return null;
    } catch (e) {
      _state = RunnerState.error;
      _errorMessage = 'Registration submission failed. Please try again.';
      notifyListeners();
      return null;
    }
  }

  Future<bool> updateMedical({
    required String emergencyName,
    required String emergencyRelation,
    required String emergencyPhone,
    required String bloodGroup,
    String? medicalNotes,
  }) async {
    try {
      final updated = await _api.updateRunnerMedical({
        'emergencyName': emergencyName,
        'emergencyRelation': emergencyRelation,
        'emergencyPhone': emergencyPhone,
        'bloodGroup': bloodGroup,
        if (medicalNotes != null) 'medicalNotes': medicalNotes,
      });
      _registration = updated;
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateProfile({
    required String firstName,
    required String lastName,
    required String phone,
    required String bibName,
    required String tshirtSize,
    required String city,
    required String state,
    required String pincode,
    String? runningClub,
  }) async {
    try {
      final updated = await _api.updateRunnerProfile({
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'bibName': bibName,
        'tshirtSize': tshirtSize,
        'city': city,
        'state': state,
        'pincode': pincode,
        if (runningClub != null) 'runningClub': runningClub,
      });
      _registration = updated;
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }
}
