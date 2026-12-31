import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config/app_theme.dart';
import '../core/utils/runner_documents.dart';
import '../models/runner_hub_helpers.dart';
import '../models/runner_model.dart';

/// Wallet-style race pass (Apple/Google Wallet feel): night card with a gold edge, ticket notches,
/// a light sheen that sweeps once on open and follows the finger when the card is tilted, and the
/// expo QR on a white panel so scanners read it reliably in any theme.
class WalletPass extends StatefulWidget {
  final RunnerRegistration registration;

  /// Shown instead of the QR while the race is unpaid.
  final VoidCallback? onPay;
  const WalletPass({super.key, required this.registration, this.onPay});

  @override
  State<WalletPass> createState() => _WalletPassState();
}

class _WalletPassState extends State<WalletPass>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  /// Tilt from the finger, each axis -1..1.
  Offset _tilt = Offset.zero;

  RunnerRegistration get r => widget.registration;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
        _sweep.forward();
      }
    });
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d, Size size) {
    final x = (d.localPosition.dx / size.width * 2 - 1).clamp(-1.0, 1.0);
    final y = (d.localPosition.dy / size.height * 2 - 1).clamp(-1.0, 1.0);
    setState(() => _tilt = Offset(x, y));
  }

  void _release() => setState(() => _tilt = Offset.zero);

  bool get _paid =>
      r.paymentStatus == 'CONFIRMED' && (r.qrCodeToken ?? '').isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return LayoutBuilder(
      builder: (_, c) {
        final size = Size(c.maxWidth, c.maxWidth * 1.45);
        return GestureDetector(
          onPanStart: reduce ? null : (_) => HapticFeedback.selectionClick(),
          onPanUpdate: reduce ? null : (d) => _drag(d, size),
          onPanEnd: reduce ? null : (_) => _release(),
          onPanCancel: reduce ? null : _release,
          child: TweenAnimationBuilder<Offset>(
            tween: Tween(end: _tilt),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            builder: (_, t, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0009)
                ..rotateX(-t.dy * 0.12)
                ..rotateY(t.dx * 0.12),
              child: Stack(
                children: [
                  child!,
                  Positioned.fill(child: IgnorePointer(child: _sheen(t))),
                ],
              ),
            ),
            child: _card(),
          ),
        );
      },
    );
  }

  /// A diagonal band of light: sweeps across once, then sits where the finger tilts it.
  Widget _sheen(Offset tilt) => AnimatedBuilder(
    animation: _sweep,
    builder: (_, _) {
      final sweeping = _sweep.isAnimating;
      final pos = sweeping
          ? Curves.easeInOut.transform(_sweep.value) * 2.4 - 1.2
          : tilt.dx * 0.9;
      final strength = sweeping
          ? math.sin(_sweep.value * math.pi) * 0.22
          : (tilt.distance.clamp(0, 1) * 0.18);
      if (strength <= 0.01) return const SizedBox.shrink();
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.rXl),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1 + pos, -1),
              end: Alignment(1 + pos, 1),
              colors: [
                Colors.white.withValues(alpha: 0),
                const Color(0xFFFFE7B0).withValues(alpha: strength),
                Colors.white.withValues(alpha: strength * 0.8),
                Colors.white.withValues(alpha: 0),
              ],
              stops: const [0.30, 0.45, 0.52, 0.66],
            ),
          ),
        ),
      );
    },
  );

  Widget _card() {
    final ops = RunnerCategoryOps.fromRegistration(r);
    final bib = (r.bibNumber ?? '').isNotEmpty ? r.bibNumber! : null;
    final kit = (r.kitCollectedAt ?? '').isNotEmpty;
    final gold = AppTheme.stupaGold;
    const ivory = Color(0xFFF6EFE3);
    final soft = ivory.withValues(alpha: 0.62);

    Widget field(String label, String value, {bool end = false}) => Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 9.5,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w600,
            color: gold,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: ivory,
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.rXl),
        border: Border.all(color: gold.withValues(alpha: 0.55)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A1214), Color(0xFF1A1110), Color(0xFF0B0A09)],
          stops: [0, 0.45, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 30,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.rXl),
        child: Stack(
          children: [
            // Faint heritage pattern: concentric arcs like the Vishwa Shanti Stupa dome.
            Positioned(
              right: -60,
              top: -60,
              child: CustomPaint(
                size: const Size(240, 240),
                painter: _ArcsPainter(gold.withValues(alpha: 0.10)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/images/mainLogo_transparent.png',
                        height: 30,
                        errorBuilder: (_, _, _) =>
                            Icon(Icons.directions_run_rounded, color: gold),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'RAJGIR MARATHON 2027',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w600,
                            color: soft,
                          ),
                        ),
                      ),
                      _status(kit),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    r.distance,
                    style: AppTheme.display(46, color: ivory, height: 1),
                  ),
                  Text(
                    r.raceTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: soft),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: field('Runner', r.fullName)),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'BIB',
                              style: TextStyle(
                                fontSize: 9.5,
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w600,
                              color: gold,
                            ),
                          ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                bib ?? 'Soon',
                                style: AppTheme.display(
                                  bib == null ? 22 : 34,
                                  color: ivory,
                                  height: 1.05,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: field(
                          'Race day',
                          RunnerEventInfo.raceDateDisplay,
                        ),
                      ),
                      Expanded(
                        child: field('Gun time', ops.formattedStartTime),
                      ),
                      Expanded(
                        child: field(
                          'Blood · Tee',
                          '${r.bloodGroup} · ${r.tshirtSize}',
                          end: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _Perforation(color: gold.withValues(alpha: 0.4)),
                  const SizedBox(height: 18),
                  Center(child: _paid ? _qr() : _locked()),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      r.registrationNumber,
                      style: TextStyle(
                        fontSize: 12.5,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w600,
                        color: soft,
                      ),
                    ),
                  ),
                  if (_paid)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Scan at expo bib desk',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: soft),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _status(bool kit) {
    final (label, color) = !_paid
        ? ('Payment due', const Color(0xFFFFB4B4))
        : kit
        ? ('Kit collected', const Color(0xFF9BE3B0))
        : ('Confirmed', AppTheme.stupaGold);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: color.withValues(alpha: 0.6)),
        color: color.withValues(alpha: 0.12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _qr() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppTheme.rLg),
    ),
    child: QrImageView(
      data: RunnerDocuments.qrPayload(r),
      size: 176,
      padding: EdgeInsets.zero,
      backgroundColor: Colors.white,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: Color(0xFF15120F),
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Color(0xFF15120F),
      ),
    ),
  );

  Widget _locked() => Container(
    width: 200,
    padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(AppTheme.rLg),
      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
    ),
    child: Column(
      children: [
        Icon(Icons.lock_outline_rounded, color: AppTheme.stupaGold, size: 30),
        const SizedBox(height: 8),
        const Text(
          'Your expo QR unlocks after payment',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: Color(0xFFF6EFE3)),
        ),
        if (widget.onPay != null) ...[
          const SizedBox(height: 10),
          FilledButton(
            onPressed: widget.onPay,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            child: const Text('Pay now'),
          ),
        ],
      ],
    ),
  );
}

/// Ticket tear line: a dashed rule with a half-circle notch cut at each edge.
class _Perforation extends StatelessWidget {
  final Color color;
  const _Perforation({required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 20,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          left: 8,
          right: 8,
          child: CustomPaint(painter: _DashPainter(color)),
        ),
        for (final left in [true, false])
          Positioned(
            left: left ? -32 : null,
            right: left ? null : -32,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: AppTheme.baseCanvas,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    ),
  );
}

class _DashPainter extends CustomPainter {
  final Color color;
  _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    final y = size.height / 2;
    for (double x = 0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

class _ArcsPainter extends CustomPainter {
  final Color color;
  _ArcsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final c = size.center(Offset.zero);
    for (var i = 1; i <= 6; i++) {
      canvas.drawCircle(c, i * size.width / 13, p);
    }
  }

  @override
  bool shouldRepaint(_ArcsPainter old) => old.color != color;
}
