import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_model.dart';
import '../../widgets/ui.dart';
import 'digital_bib_screen.dart';
import 'runner_choose_race_screen.dart';
import 'runner_invoice_screen.dart';
import 'runner_medical_screen.dart';
import 'runner_profile_screen.dart';
import 'runner_splits_screen.dart';
import 'runner_training_screen.dart';

enum RunnerModule { bib, splits, training, medical, invoice, profile }

/// Fetches the signed-in runner's registration once and routes directly to
/// the requested module screen (used by drawer links).
class RunnerModuleLauncher extends StatefulWidget {
  final RunnerModule module;
  const RunnerModuleLauncher({super.key, required this.module});

  @override
  State<RunnerModuleLauncher> createState() => _RunnerModuleLauncherState();
}

class _RunnerModuleLauncherState extends State<RunnerModuleLauncher> {
  String? _error;
  bool _raceNotChosen = false;

  @override
  void initState() {
    super.initState();
    _launch();
  }

  Widget _screenFor(RunnerRegistration reg) {
    switch (widget.module) {
      case RunnerModule.bib:
        return DigitalBibScreen(registration: reg);
      case RunnerModule.splits:
        return RunnerSplitsScreen(registration: reg);
      case RunnerModule.training:
        return RunnerTrainingScreen(registration: reg);
      case RunnerModule.medical:
        return RunnerMedicalScreen(registration: reg);
      case RunnerModule.invoice:
        return RunnerInvoiceScreen(registration: reg);
      case RunnerModule.profile:
        return RunnerProfileScreen(registration: reg);
    }
  }

  String get _title {
    switch (widget.module) {
      case RunnerModule.bib:
        return 'Bib Pass';
      case RunnerModule.splits:
        return 'Results & Splits';
      case RunnerModule.training:
        return 'Training Plan';
      case RunnerModule.medical:
        return 'Medical Profile';
      case RunnerModule.invoice:
        return 'Invoice & Certificate';
      case RunnerModule.profile:
        return 'Profile & Account';
    }
  }

  Future<void> _launch() async {
    setState(() {
      _error = null;
      _raceNotChosen = false;
    });
    try {
      final status = await ApiClient().getRunnerMeStatus();
      if (!mounted) return;
      // The saved details can be edited before a race is chosen.
      if (status.raceNotChosen &&
          (widget.module == RunnerModule.medical ||
              widget.module == RunnerModule.profile)) {
        final mine = await ApiClient().getMyRegistration();
        if (!mounted) return;
        if (mine.profile != null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) =>
                  _screenFor(RunnerRegistration.fromJson(mine.profile!)),
            ),
          );
          return;
        }
      }
      if (status.raceNotChosen || status.registration == null) {
        setState(() => _raceNotChosen = true);
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => _screenFor(status.registration!)),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.statusCode == 429
              ? 'Too many requests. Please wait a few seconds and retry.'
              : e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load your runner record.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: Text(_title)),
      body: !_raceNotChosen && _error == null
          ? const SkeletonList(count: 3, height: 110)
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _raceNotChosen
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.flag_outlined,
                            size: 46,
                            color: AppTheme.crimsonPrimary,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Choose your race first',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Pick a race category to unlock your bib pass, splits, training plan, and invoice.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const RunnerChooseRaceScreen(),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.crimsonPrimary,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Choose a Race'),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 42,
                            color: AppTheme.crimsonPrimary,
                          ),
                          const SizedBox(height: 10),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 14),
                          OutlinedButton(
                            onPressed: _launch,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
              ),
            ),
    );
  }
}
