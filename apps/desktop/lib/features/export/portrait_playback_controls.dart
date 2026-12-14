import 'dart:async';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';

import '../../components/cs_button.dart';

class PortraitPlaybackControls extends StatelessWidget {
  const PortraitPlaybackControls({
    super.key,
    required this.player,
    this.onTogglePlayPause,
  });

  final Player player;
  final VoidCallback? onTogglePlayPause;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final duration = player.state.duration.inMilliseconds.toDouble();
    return Row(
      children: [
        StreamBuilder<bool>(
          stream: player.stream.playing,
          initialData: player.state.playing,
          builder: (context, snapshot) {
            final playing = snapshot.data == true;
            return CsButton(
              label: Text(playing ? l10n.portraitPause : l10n.portraitPlay),
              icon: playing ? LucideIcons.pause : LucideIcons.play,
              variant: CsButtonVariant.ghost,
              size: CsButtonSize.sm,
              onPressed:
                  onTogglePlayPause ?? () => unawaited(player.playOrPause()),
            );
          },
        ),
        Expanded(
          child: StreamBuilder<Duration>(
            stream: player.stream.position,
            initialData: player.state.position,
            builder: (context, snapshot) => Slider(
              value: (snapshot.data?.inMilliseconds ?? 0)
                  .clamp(0, duration)
                  .toDouble(),
              max: duration,
              onChanged: (value) =>
                  unawaited(player.seek(Duration(milliseconds: value.round()))),
            ),
          ),
        ),
      ],
    );
  }
}
