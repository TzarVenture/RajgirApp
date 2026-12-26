import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_theme.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/ui.dart';

/// Opens a preview of the runner's share card (4:5, Instagram-ready) with a Share button.
Future<void> showShareCard(BuildContext context, RunnerRegistration reg) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ShareSheet(reg: reg),
    );

class _ShareSheet extends StatefulWidget {
  final RunnerRegistration reg;
  const _ShareSheet({required this.reg});

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _key = GlobalKey();
  bool _busy = false;

  RaceResult? get _finish {
    final r = widget.reg.result;
    return r != null && r.status == 'FINISHED' && r.netTimeSeconds != null
        ? r
        : null;
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final boundary =
          _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(
        pixelRatio: 1080 / boundary.size.width,
      );
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw Exception('No image');
      final reg = widget.reg;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              png.buffer.asUint8List(),
              mimeType: 'image/png',
              name: 'rajgir-marathon-${reg.distance.replaceAll(' ', '')}.png',
            ),
          ],
          text: _finish != null
              ? 'I finished the ${reg.distance} at Rajgir Marathon 2027 in ${_finish!.formatSeconds(_finish!.netTimeSeconds)}! #RajgirMarathon'
              : 'I am running the ${reg.distance} at Rajgir Marathon 2027 on 21 Nov. #RajgirMarathon',
        ),
      );
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Could not share the card. Please try again.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Share your race',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 14),
        Flexible(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: RepaintBoundary(
                key: _key,
                child: AspectRatio(
                  aspectRatio: 4 / 5,
                  child: ShareCardArt(reg: widget.reg, finish: _finish),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy ? null : _share,
          icon: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.ios_share_rounded),
          label: Text(_busy ? 'Preparing…' : 'Share'),
        ),
      ],
    ),
  );
}

/// The card itself. Fixed light-on-red colours so it looks the same in light and dark mode.
class ShareCardArt extends StatelessWidget {
  final RunnerRegistration reg;
  final RaceResult? finish;
  const ShareCardArt({super.key, required this.reg, this.finish});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      // Everything scales with the card width, so the saved image matches the preview.
      final u = box.maxWidth / 100;
      final ops = RunnerCategoryOps.fromRegistration(reg);
      final bib = (reg.bibNumber ?? '').isEmpty ? null : reg.bibNumber;
      const white70 = Color(0xB3FFFFFF);
      return MediaQuery.withNoTextScaling(
        child: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/images/hero-scene.jpg'),
              fit: BoxFit.cover,
            ),
          ),
          child: Container(
            padding: EdgeInsets.all(7 * u),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xCCE31B23),
                  Color(0xE69E0F15),
                  Color(0xF51A0507),
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RAJGIR MARATHON 2027',
                  style: TextStyle(
                    fontSize: 4 * u,
                    letterSpacing: 0.5 * u,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Run Through History · 21 Nov',
                  style: TextStyle(fontSize: 3.4 * u, color: white70),
                ),
                const Spacer(),
                Text(
                  finish != null ? 'I FINISHED' : 'I\'M RUNNING',
                  style: TextStyle(
                    fontSize: 5 * u,
                    letterSpacing: 0.4 * u,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFF2C46A),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    reg.distance,
                    style: TextStyle(
                      fontSize: 20 * u,
                      height: 1,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.6 * u,
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(height: 1.5 * u),
                Text(
                  reg.raceTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 4.2 * u, color: white70),
                ),
                SizedBox(height: 5 * u),
                Container(height: 0.3 * u, color: const Color(0x33FFFFFF)),
                SizedBox(height: 4 * u),
                Row(
                  children: [
                    Expanded(
                      child: _fact(
                        u,
                        finish != null
                            ? finish!.formatSeconds(finish!.netTimeSeconds)
                            : ops.formattedStartTime,
                        finish != null ? 'Finish time' : 'Gun time',
                      ),
                    ),
                    Expanded(
                      child: _fact(u, bib != null ? '#$bib' : '—', 'Bib'),
                    ),
                    if (finish?.overallRank != null)
                      Expanded(
                        child: _fact(u, '#${finish!.overallRank}', 'Overall'),
                      )
                    else
                      Expanded(child: _fact(u, 'Rajgir', 'Bihar')),
                  ],
                ),
                SizedBox(height: 5 * u),
                Text(
                  '${reg.firstName.isEmpty ? 'Runner' : reg.firstName} · #RajgirMarathon',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 3.6 * u,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _fact(double u, String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: TextStyle(
            fontSize: 6 * u,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      Text(
        label,
        style: TextStyle(fontSize: 3.2 * u, color: const Color(0xB3FFFFFF)),
      ),
    ],
  );
}
