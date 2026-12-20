import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/fall_cause.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../services/app_info.dart';
import '../services/feedback.dart';
import '../services/purchase_service.dart';
import '../services/score_repository.dart';
import '../services/supporter_pack.dart';
import 'design.dart';
import 'format.dart';
import 'name_dialog.dart';
import 'supporter_pack_dialog.dart';
import 'trophies_screen.dart';
import 'widgets.dart';

/// The settings sheet from the menu's gear: sound, vibration, motion, the
/// name, the tutorial and the player's own numbers. Every change is saved
/// at once.
Future<void> showSettingsSheet(BuildContext context, ParkourRushGame game) {
  final navigator = Navigator.of(context);
  final words = MaterialLocalizations.of(context);
  return navigator.push(
    _SettingsRoute(
      game,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      barrierLabel: words.scrimLabel,
      barrierOnTapHint: words.scrimOnTapHint(words.bottomSheetLabel),
    ),
  );
}

/// The bottom sheet's route (what `showModalBottomSheet` pushes), with the
/// sheet sounds.
class _SettingsRoute extends ModalBottomSheetRoute<void>
    with SheetSounds<void> {
  _SettingsRoute(
    this.game, {
    required super.capturedThemes,
    required super.barrierLabel,
    required super.barrierOnTapHint,
  }) : super(
         builder: (_) => _SettingsSheet(game: game),
         isScrollControlled: true,
         useSafeArea: true,
         backgroundColor: Colors.transparent,
         modalBarrierColor: Palette.scrim,
         sheetAnimationStyle: AnimationStyle(
           duration: Motion.dialogIn,
           reverseDuration: const Duration(milliseconds: 200),
           curve: Curves.easeOutCubic,
         ),
       );

  final ParkourRushGame game;

  @override
  GameFeedback get feedback => game.feedback;
}

/// The short name of each cause, for "HOW YOU FELL".
String _fallName(FallCause c) => switch (c) {
  FallCause.shutters => 'Shutters',
  FallCause.acUnit => 'Air conditioners',
  FallCause.balcony => 'Balconies',
  FallCause.gap => 'Gaps',
  FallCause.pot => 'Flower pots',
  FallCause.pigeon => 'Pigeons',
  FallCause.cradle => 'Window cradles',
  FallCause.gust => 'Gusts',
  FallCause.neonSign => 'Neon signs',
  FallCause.powerLine => 'Power lines',
  FallCause.spaceJunk => 'Space junk',
  FallCause.grip => 'Out of grip',
  FallCause.tooFar => 'Too far to jump',
};

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.game});

  final ParkourRushGame game;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  static const _maxFalls = 5;

  /// Read once per opening.
  late final Future<int> _best = widget.game.scores.bestScore();
  late final Future<String?> _version = appVersionLabel();

  ParkourRushGame get game => widget.game;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height * 0.85),
      child: Panel(
        padding: EdgeInsets.zero,
        radius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: ValueListenableBuilder(
          valueListenable: game.progress,
          builder: (context, p, _) => ListView(
            shrinkWrap: true,
            padding: EdgeInsets.fromLTRB(24, 8, 24, bottom + 16),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Palette.uiInk.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const SizedBox(width: 44),
                  const Expanded(
                    child: Text(
                      'SETTINGS',
                      textAlign: TextAlign.center,
                      style: dialogTitleStyle,
                    ),
                  ),
                  RoundIconButton(
                    icon: Icons.close_rounded,
                    semanticLabel: 'Close',
                    sound: PressSound.back,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _rows([
                ToggleRow(
                  icon: Icons.music_note_rounded,
                  label: 'Music',
                  value: p.settings.music,
                  minHeight: 56,
                  onChanged: (v) =>
                      game.progress.updateSettings((s) => s.copyWith(music: v)),
                ),
                ToggleRow(
                  icon: Icons.volume_up_rounded,
                  label: 'Sound effects',
                  value: p.settings.sfx,
                  minHeight: 56,
                  onChanged: (v) =>
                      game.progress.updateSettings((s) => s.copyWith(sfx: v)),
                ),
                ToggleRow(
                  icon: Icons.vibration_rounded,
                  label: 'Vibration',
                  value: p.settings.haptics,
                  minHeight: 56,
                  haptic: HapticLevel.medium,
                  onChanged: (v) => game.progress.updateSettings(
                    (s) => s.copyWith(haptics: v),
                  ),
                ),
                ToggleRow(
                  icon: Icons.motion_photos_off_rounded,
                  label: 'Reduce motion',
                  caption: 'Less shaking and flashing',
                  value: p.settings.reduceMotion,
                  minHeight: 56,
                  onChanged: (v) => game.progress.updateSettings(
                    (s) => s.copyWith(reduceMotion: v),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              _rows([
                _LinkRow(
                  icon: Icons.person_rounded,
                  label: 'Name',
                  value: p.playerName ?? ScoreEntry.defaultName,
                  trailing: const Icon(
                    Icons.edit_rounded,
                    size: 20,
                    color: Palette.uiInk,
                  ),
                  spoken:
                      'Name, ${p.playerName ?? ScoreEntry.defaultName}, edit',
                  onTap: () =>
                      showNameDialog(context, game, fromSettings: true),
                ),
                _LinkRow(
                  icon: Icons.replay_rounded,
                  label: 'Replay tutorial',
                  trailing: _chevron,
                  spoken: 'Replay tutorial',
                  onTap: () {
                    game.progress.setTutorialDone(false);
                    Toast.show(
                      context,
                      'The tutorial plays on your next climb',
                    );
                  },
                ),
              ]),
              if (game.pack case final pack?) ...[
                const SizedBox(height: 16),
                _rows([
                  ValueListenableBuilder(
                    valueListenable: pack.listing,
                    builder: (context, l, _) => _packRow(p.supporter, l),
                  ),
                  _RestoreRow(pack: pack),
                ]),
              ],
              const SizedBox(height: 24),
              const _SectionLabel('STATS'),
              const SizedBox(height: 8),
              FutureBuilder(
                future: _best,
                builder: (_, best) => _stats(p.stats, best.data ?? 0),
              ),
              const SizedBox(height: 16),
              const _SectionLabel('HOW YOU FELL'),
              const SizedBox(height: 8),
              _falls(p.stats.falls),
              const SizedBox(height: 12),
              TrophiesRow(game: game),
              const SizedBox(height: 24),
              ValueListenableBuilder(
                valueListenable: game.ads.privacyOptionsRequired,
                builder: (context, required, _) => _rows([
                  if (required)
                    _LinkRow(
                      icon: Icons.privacy_tip_rounded,
                      label: 'Privacy choices',
                      trailing: _chevron,
                      spoken: 'Privacy choices, opens the consent form',
                      onTap: () async {
                        if (!await game.ads.showPrivacyOptions() &&
                            context.mounted) {
                          Toast.show(context, _cantOpen);
                        }
                      },
                    ),
                  _LinkRow(
                    icon: Icons.description_rounded,
                    label: 'Privacy policy',
                    trailing: const Icon(
                      Icons.open_in_new_rounded,
                      size: 20,
                      color: Palette.uiInk,
                    ),
                    spoken: 'Privacy policy, opens in your browser',
                    onTap: () async {
                      if (!await openInBrowser(kPrivacyPolicyUrl) &&
                          context.mounted) {
                        Toast.show(context, _cantOpen);
                      }
                    },
                  ),
                ]),
              ),
              const SizedBox(height: 24),
              FutureBuilder(
                future: _version,
                builder: (_, v) => Text(
                  v.data == null ? '' : 'Version ${v.data}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Palette.uiInk.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The Supporter Pack row: the price, Pending, Not available or Owned.
  Widget _packRow(bool owned, PackListing l) {
    final Widget trailing;
    final String spoken;
    if (owned) {
      spoken = 'Supporter Pack, owned';
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Palette.success,
              shape: BoxShape.circle,
              border: Border.all(color: Palette.uiInk, width: 2),
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 16,
              color: Palette.uiInk,
            ),
          ),
          const SizedBox(width: 6),
          Text('Owned', style: _trailingStyle(0.7)),
        ],
      );
    } else if (l.pending) {
      spoken = 'Supporter Pack, purchase pending';
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 14,
            color: Palette.uiInk.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 4),
          Text('Pending', style: _trailingStyle(0.7)),
        ],
      );
    } else if (l.status == PackStatus.unavailable) {
      spoken = 'Supporter Pack, not available';
      trailing = Text('Not available', style: _trailingStyle(0.6));
    } else {
      spoken =
          'Supporter Pack${l.price == null ? '' : ', ${l.price}'}, '
          'opens details';
      trailing = PackPriceChip(listing: l);
    }
    return _LinkRow(
      icon: Icons.star_rounded,
      leading: const SupporterStar(size: 28, icon: 18),
      label: 'Supporter Pack',
      trailing: trailing,
      spoken: spoken,
      onTap: owned ? null : () => showSupporterPack(context, game),
    );
  }

  /// A well of rows divided by thin ink lines.
  Widget _rows(List<Widget> rows) => Well(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0)
            Container(height: 2, color: Palette.uiInk.withValues(alpha: 0.1)),
          r,
        ],
      ],
    ),
  );

  Widget _stats(PlayStats s, int best) {
    final time = timePlayed(s.secondsPlayed);
    final zone = s.bestZone < 0 ? null : kZones[s.bestZone].name;
    final tiles = [
      ('Climbs', formatCount(s.climbs), formatCount(s.climbs)),
      ('Time played', time.text, time.spoken),
      (
        'Best height',
        best > 0 ? '${best}m' : '—',
        best > 0 ? '$best meters' : 'none',
      ),
      (
        'Weekly best zone',
        zone ?? '—',
        zone == null ? 'none' : sentenceCase(zone),
      ),
      ('Coins earned', formatCount(s.coinsEarned), formatCount(s.coinsEarned)),
    ];
    return Well(
      child: LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (label, value, spoken) in tiles)
                SizedBox(
                  width: w,
                  child: Semantics(
                    label: '$label, $spoken',
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: Palette.uiInk,
                          ),
                        ),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Palette.uiInk.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _falls(Map<FallCause, int> falls) {
    final sorted = falls.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Well(
      child: sorted.isEmpty
          ? Text(
              'No falls yet',
              style: bodyTextStyle.copyWith(
                fontWeight: FontWeight.w700,
                color: Palette.uiInk.withValues(alpha: 0.6),
              ),
            )
          : Column(
              children: [
                for (final e in sorted.take(_maxFalls))
                  Semantics(
                    label:
                        '${_fallName(e.key)}, '
                        '${e.value == 1 ? '1 fall' : '${formatCount(e.value)} falls'}',
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(_fallName(e.key), style: bodyTextStyle),
                          ),
                          Text(formatCount(e.value), style: bodyTextStyle),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w900,
      letterSpacing: 1.5,
      color: Palette.uiInk.withValues(alpha: 0.6),
    ),
  );
}

/// A row that opens something: label, optional value, trailing widget. A
/// row without [onTap] is not a button.
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.trailing,
    required this.spoken,
    required this.onTap,
    this.value,
    this.leading,
  });

  final IconData icon;

  /// Drawn instead of [icon] (the Supporter star).
  final Widget? leading;
  final String label;
  final String? value;
  final Widget trailing;
  final String spoken;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: onTap != null,
    label: spoken,
    excludeSemantics: true,
    child: Pressable(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            leading ?? Icon(icon, size: 24, color: Palette.uiInk),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: rowTextStyle)),
            if (value != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: rowTextStyle.copyWith(
                    color: Palette.uiInk.withValues(alpha: 0.7),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            trailing,
          ],
        ),
      ),
    ),
  );
}

const _chevron = Icon(
  Icons.chevron_right_rounded,
  size: 20,
  color: Palette.uiInk,
);

const _cantOpen = "Can't open that right now";

TextStyle _trailingStyle(double alpha) => TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w800,
  color: Palette.uiInk.withValues(alpha: alpha),
);

/// Restore purchases: a spinner while the store answers, then a toast.
class _RestoreRow extends StatefulWidget {
  const _RestoreRow({required this.pack});

  final SupporterPack pack;

  @override
  State<_RestoreRow> createState() => _RestoreRowState();
}

class _RestoreRowState extends State<_RestoreRow> {
  bool _working = false;

  Future<void> _restore() async {
    if (_working) return;
    setState(() => _working = true);
    final (:result, :coins) = await widget.pack.restore();
    if (!mounted) return;
    setState(() => _working = false);
    Toast.show(context, switch (result) {
      RestoreResult.restored when coins > 0 =>
        'Supporter Pack restored, plus ${formatCount(coins)} coins',
      RestoreResult.restored => 'Supporter Pack restored',
      RestoreResult.nothing => 'Nothing to restore',
      RestoreResult.failed => "Can't reach the store. Try again later.",
    });
  }

  @override
  Widget build(BuildContext context) => _LinkRow(
    icon: Icons.restore_rounded,
    label: 'Restore purchases',
    spoken: _working ? 'Restoring purchases' : 'Restore purchases',
    trailing: _working
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: Palette.uiInk,
            ),
          )
        : _chevron,
    onTap: _restore,
  );
}
