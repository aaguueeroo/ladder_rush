import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../services/score_repository.dart';
import 'widgets.dart';

/// Asks for the leaderboard name: once after a climb
/// ([ParkourRushGame.namePrompt]; [topTen] adds "You made the top 10!"),
/// or from Settings. "Not now" or an empty name saves "Climber". Saving
/// renames the on-phone entries made under the old name.
Future<void> showNameDialog(
  BuildContext context,
  ParkourRushGame game, {
  required bool fromSettings,
  bool topTen = false,
}) async {
  final stored = game.progress.value.playerName;
  final alias = stored == null ? await game.online.playerName() : null;
  if (!context.mounted) return;
  final name = await showAppDialog<String>(
    context,
    builder: (_) => _NameDialog(
      initial: stored ?? alias ?? '',
      fromSettings: fromSettings,
      topTen: topTen,
    ),
  );
  final clean = ScoreEntry.cleanName(name ?? '');
  if (name == null && fromSettings) return;
  await game.renamePlayer(clean);
  if (context.mounted && name != null) Toast.show(context, 'Name saved');
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.initial,
    required this.fromSettings,
    required this.topTen,
  });

  final String initial;
  final bool fromSettings;
  final bool topTen;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_text.text);

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Palette.uiInk, width: 3),
    );
    return AppDialog(
      title: widget.fromSettings ? 'Your name' : 'Name your climber',
      children: [
        if (widget.fromSettings || widget.topTen) ...[
          Text(
            widget.fromSettings
                ? 'It shows in your top 10 on this phone.'
                : 'You made the top 10!',
            textAlign: TextAlign.center,
            style: bodyTextStyle.copyWith(
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Semantics(
          label: 'Climber name, 14 characters at most',
          child: TextField(
            controller: _text,
            autofocus: true,
            maxLength: ScoreEntry.maxNameLength,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.words,
            autocorrect: false,
            enableSuggestions: false,
            smartDashesType: SmartDashesType.disabled,
            smartQuotesType: SmartQuotesType.disabled,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk,
            ),
            decoration: InputDecoration(
              hintText: ScoreEntry.defaultName,
              counterText: '',
              filled: true,
              fillColor: Colors.white,
              border: border,
              enabledBorder: border,
              focusedBorder: border,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ChunkyButton(
          label: 'SAVE',
          sound: PressSound.primary,
          onPressed: _save,
        ),
        const SizedBox(height: 8),
        QuietButton(
          label: 'Not now',
          sound: PressSound.back,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
