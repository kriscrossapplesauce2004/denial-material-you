import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import 'bar_button.dart';

/// Compact live recording pill in the top bar whenever screen recording is
/// active (Denial's `screenRecordingProvider`):
/// pulsing `error`/`tertiary` indicator dot + tabular `MM:SS` elapsed timer +
/// live audio wave bars + 1-click Stop.
class RecordingPill extends ConsumerStatefulWidget {
  const RecordingPill({super.key});

  @override
  ConsumerState<RecordingPill> createState() => _RecordingPillState();
}

class _RecordingPillState extends ConsumerState<RecordingPill> {
  Timer? _timer;
  DateTime? _sdkStartedAt;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _ensureTimer(bool active) {
    if (active && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!active && _timer != null) {
      _timer?.cancel();
      _timer = null;
      _sdkStartedAt = null;
    }
  }

  String _formatElapsed(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final mm = (total ~/ 60).toString().padLeft(2, '0');
    final ss = (total % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final sdkRec = ref.watch(screenRecordingProvider);
    final active = sdkRec.recording;
    _ensureTimer(active);
    if (!active) return const SizedBox.shrink();

    final startedAt = _sdkStartedAt ??= DateTime.now();
    final elapsed = DateTime.now().difference(startedAt);
    final scheme = Theme.of(context).colorScheme;
    // No audio meter is exposed by Denial's recorder yet; keep a calm wave.
    const audioLevel = 0.4;

    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: SpringValue(
        from: 0.85,
        value: 1.0,
        spring: LiquidSprings.growIn,
        builder: (context, s, child) =>
            Transform.scale(scale: s.clamp(0.8, 1.06), child: child),
        child: BarButton(
          surface: BarButtonSurface.tinted,
          selected: true,
          label: 'Stop screen recording, ${_formatElapsed(elapsed)}',
          tooltip: 'Click to stop recording',
          padding: const EdgeInsets.symmetric(horizontal: 10),
          onPressed: () {
            if (sdkRec.recording) {
              ref.read(screenRecordingProvider.notifier).toggle();
            }
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: scheme.error,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _formatElapsed(elapsed),
                style: TextStyle(
                  color: scheme.onSecondaryContainer,
                  fontVariations: const [FontVariation('wght', 650)],
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              _MiniAudioWave(
                level: audioLevel,
                phase: elapsed.inSeconds,
                color: scheme.error,
              ),
              const SizedBox(width: 6),
              Icon(Symbols.stopFilled, size: 15, color: scheme.error),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniAudioWave extends StatelessWidget {
  const _MiniAudioWave({
    required this.level,
    required this.phase,
    required this.color,
  });

  final double level;
  final int phase;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final base = level.clamp(0.15, 1.0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Container(
            width: 2.2,
            height:
                4 + 8 * base * (0.55 + 0.45 * math.sin(phase + i * 1.4).abs()),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ],
    );
  }
}
