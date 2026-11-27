import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../config/app_theme.dart';
import '../../models/runner_model.dart';

class DigitalBibScreen extends StatelessWidget {
  final RunnerRegistration registration;
  const DigitalBibScreen({super.key, required this.registration});

  @override
  Widget build(BuildContext context) {
    final bibNum = registration.bibNumber ?? 'REG-${registration.registrationNumber.substring(0, 8)}';
    final qrData = registration.qrCodeToken ?? registration.registrationNumber;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Digital Race Bib', style: TextStyle(color: Colors.white)),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // The Official Physical Bib Representation Card
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Top Crimson Band
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        decoration: const BoxDecoration(
                          color: AppTheme.crimsonPrimary,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(20),
                            topRight: Radius.circular(20),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'RAJGIR MARATHON 2027',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.stupaGold,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                registration.distance,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Bib Body
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                        child: Column(
                          children: [
                            // Big Printed Bib Number
                            Text(
                              bibNum,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 52,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 4,
                                color: AppTheme.obsidianHeadings,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              registration.bibName,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                                color: AppTheme.crimsonPrimary,
                              ),
                            ),
                            const SizedBox(height: 20),

                            // QR Code for Expo Kit Pickup & Verification
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.borderLight, width: 1.5),
                              ),
                              child: QrImageView(
                                data: qrData,
                                version: QrVersions.auto,
                                size: 160.0,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'SCAN AT EXPO DESK FOR RACE KIT PICKUP',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                color: AppTheme.slateMuted,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Bottom Info Ribbon
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        decoration: const BoxDecoration(
                          color: AppTheme.warmHeritage,
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(20),
                            bottomRight: Radius.circular(20),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Blood: ${registration.bloodGroup}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.crimsonPrimary,
                              ),
                            ),
                            Text(
                              'Wave: ${registration.startWave ?? 'A'}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.obsidianHeadings,
                              ),
                            ),
                            Text(
                              'T-Shirt: ${registration.tshirtSize}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.obsidianHeadings,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Present this digital pass at the Rajgir Convention Centre Expo\nalong with an official Govt. Photo ID for your timed chip bib and runner kit.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.white60, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
