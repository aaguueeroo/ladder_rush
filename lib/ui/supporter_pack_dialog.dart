import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/config.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/shop.dart';
import '../services/ads_config.dart';
import '../services/feedback.dart';
import '../services/purchase_service.dart';
import '../services/supporter_pack.dart';
import 'climber_preview.dart';
import 'design.dart';
import 'format.dart';
import 'widgets.dart';

// The Supporter Pack's shared pieces: one dialog for every way in (shop
// card, Gold Climber, Settings), the thank-you popup, and the gold star
// and price chip that mark the pack everywhere.

const _unavailableText = 'Store not available right now';
const _pendingToast = 'Purchase pending';
const _errorToast = "That didn't go through. Try again?";

/// The pack's first perk: with videos off there is nothing to skip, so it
/// names the free rewards instead (and loses the video icon).
const _rewardsPerk = AdsConfig.enabled
    ? 'No videos, rewards are instant'
    : 'Free revives and double rewards';
const _rewardsIcon = AdsConfig.enabled
    ? Icons.smart_display_rounded
    : Icons.redeem_rounded;

/// The Gold Climber's look, for previews.
final ClimberLook goldLook = climberById(kGoldClimberId).look;

/// Opens the Supporter Pack dialog. True when the pack was bought: the
/// celebration popup has already shown and closed by then.
Future<bool> showSupporterPack(
  BuildContext context,
  ParkourRushGame game,
) async {
  final pack = game.pack;
  if (pack == null) return false;
  unawaited(pack.refresh());
  final bought = await showAppDialog<bool>(
    context,
    builder: (_) => _PackDialog(pack: pack),
  );
  if (bought != true || !context.mounted) return false;
  await showSupporterCelebration(context, game);
  return true;
}

/// "Supporter" in gold: a gold circle with an ink star.
class SupporterStar extends StatelessWidget {
  const SupporterStar({super.key, this.size = 20, this.icon = 13});

  final double size;
  final double icon;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Palette.uiGold,
      shape: BoxShape.circle,
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: Icon(Icons.star_rounded, size: icon, color: Palette.uiInk),
  );
}

/// The store's price in a cream pill; a skeleton while it loads; the clock
/// and "Pending" for a pay-later purchase. Unavailable is the caller's.
class PackPriceChip extends StatelessWidget {
  const PackPriceChip({super.key, required this.listing});

  final PackListing listing;

  static const _skeleton = Size(56, 22);

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (listing.pending) {
      child = const Row(
        key: ValueKey('pending'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_rounded, size: 12, color: Palette.uiInk),
          SizedBox(width: 3),
          Text('Pending', style: _chipText),
        ],
      );
    } else if (listing.price == null) {
      child = Container(
        key: const ValueKey('loading'),
        width: _skeleton.width,
        height: _skeleton.height,
        decoration: BoxDecoration(
          color: Palette.creamDeep,
          borderRadius: BorderRadius.circular(11),
        ),
      );
      return AnimatedSwitcher(duration: Motion.small, child: child);
    } else {
      child = Text(
        listing.price!,
        key: const ValueKey('price'),
        style: _chipText,
      );
    }
    return AnimatedSwitcher(
      duration: Motion.small,
      child: Container(
        key: ValueKey(listing.pending),
        constraints: BoxConstraints(minHeight: _skeleton.height),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: Palette.uiCream,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: Palette.uiInk, width: 2),
        ),
        child: Center(widthFactor: 1, child: child),
      ),
    );
  }
}

const _chipText = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w900,
  color: Palette.uiInk,
  height: 1.1,
);

final _captionStyle = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w700,
  color: Palette.uiInk.withValues(alpha: 0.6),
);

/// "What do I get for $3.99?" at a glance, and BUY in one tap.
class _PackDialog extends StatefulWidget {
  const _PackDialog({required this.pack});

  final SupporterPack pack;

  @override
  State<_PackDialog> createState() => _PackDialogState();
}

class _PackDialogState extends State<_PackDialog> {
  /// The store's sheet is up: every tap here and on the scrim waits.
  bool _buying = false;
  final _still = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Supporter Pack. One purchase, yours forever. $_rewardsPerk. 2,000 '
        'coins. The Gold Climber. A Supporter star by your rank.',
        Directionality.of(context),
      );
    });
  }

  @override
  void dispose() {
    _still.dispose();
    super.dispose();
  }

  Future<void> _buy() async {
    setState(() => _buying = true);
    final result = await widget.pack.buy();
    if (!mounted) return;
    setState(() => _buying = false);
    switch (result) {
      case BuyResult.purchased:
        Navigator.of(context).pop(true);
      case BuyResult.pending:
        Toast.show(context, _pendingToast);
        Navigator.of(context).pop(false);
      case BuyResult.cancelled:
        break;
      case BuyResult.failed:
        Toast.show(context, _errorToast);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_buying,
    child: AppDialog(
      children: [
        const FittedBox(
          fit: BoxFit.scaleDown,
          child: OutlinedText(
            'SUPPORTER PACK',
            size: 32,
            stroke: 5,
            color: Palette.uiGold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'One purchase, yours forever',
          textAlign: TextAlign.center,
          style: bodyTextStyle.copyWith(
            color: Palette.uiInk.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 112,
          child: ClimberPreview(
            look: goldLook,
            jumps: _still,
            scale: 1.8,
            background: Palette.creamDeep,
            radius: 18,
            border: false,
            sparkles: true,
          ),
        ),
        const SizedBox(height: 16),
        _Perk(
          tint: Palette.success.withValues(alpha: 0.25),
          icon: const Icon(_rewardsIcon, size: 20, color: Palette.uiInk),
          text: _rewardsPerk,
        ),
        const SizedBox(height: 8),
        _Perk(
          tint: Palette.uiGold.withValues(alpha: 0.35),
          icon: const CoinIcon(size: 20),
          text: '${formatCount(kSupporterCoins)} coins',
        ),
        const SizedBox(height: 8),
        _Perk(
          tint: Palette.uiCream,
          icon: ClimberThumb(
            look: goldLook,
            size: 32,
            background: Palette.uiCream,
          ),
          text: 'The Gold Climber, only here',
        ),
        const SizedBox(height: 8),
        const _Perk(
          tint: Palette.uiGold,
          icon: Icon(Icons.star_rounded, size: 20, color: Palette.uiInk),
          text: 'A Supporter star by your rank',
        ),
        const SizedBox(height: 20),
        ValueListenableBuilder(
          valueListenable: widget.pack.listing,
          builder: (context, l, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buyButton(l),
              const SizedBox(height: 8),
              QuietButton(
                label: 'Not now',
                sound: PressSound.back,
                onPressed: () {
                  if (!_buying) Navigator.of(context).pop(false);
                },
              ),
              const SizedBox(height: 4),
              Text(
                l.status == PackStatus.unavailable
                    ? _unavailableText
                    : l.pending
                    ? _pendingToast
                    : 'One-time purchase. Restore it in Settings.',
                textAlign: TextAlign.center,
                style: l.status == PackStatus.unavailable
                    ? _captionStyle.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Palette.uiInk.withValues(alpha: 0.75),
                      )
                    : _captionStyle,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buyButton(PackListing l) {
    final price = l.price;
    if (l.status == PackStatus.available && price != null && !l.pending) {
      return ChunkyButton(
        label: 'BUY $price',
        semanticLabel: 'Buy the Supporter Pack for $price',
        busyLabel: 'Waiting for the store',
        big: true,
        sound: PressSound.primary,
        color: Palette.uiGold,
        textColor: Palette.uiInk,
        onPressedAsync: _buy,
      );
    }
    final loading = l.status == PackStatus.loading;
    return ChunkyButton(
      label: 'BUY',
      semanticLabel: l.status == PackStatus.unavailable
          ? 'Buy, dimmed, store not available right now'
          : 'Buy',
      big: true,
      enabled: false,
      trailing: loading
          ? Container(
              width: 48,
              height: 18,
              decoration: BoxDecoration(
                color: Palette.creamDeep,
                borderRadius: BorderRadius.circular(9),
              ),
            )
          : null,
    );
  }
}

/// One perk: a 36 tinted circle with an icon, then its text.
class _Perk extends StatelessWidget {
  const _Perk({required this.tint, required this.icon, required this.text});

  final Color tint;
  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Color.alphaBlend(tint, Palette.uiCream),
              shape: BoxShape.circle,
              border: Border.all(color: Palette.uiInk, width: 2),
            ),
            child: ClipOval(child: Center(child: icon)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: bodyTextStyle)),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------- celebration

/// "YOU'RE A SUPPORTER!": confetti, the Gold Climber's jump and the pack's
/// coins flying into the popup's own chip (the pack can be bought from
/// Settings, where no other chip is visible).
Future<void> showSupporterCelebration(
  BuildContext context,
  ParkourRushGame game,
) => showAppDialog<void>(
  context,
  builder: (_) =>
      _Celebration(game: game, coinsAdded: game.pack?.coinsFromLastGrant ?? 0),
);

class _Celebration extends StatefulWidget {
  const _Celebration({required this.game, required this.coinsAdded});

  final ParkourRushGame game;
  final int coinsAdded;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> {
  static const _flyDelay = Duration(milliseconds: 300);

  /// A stray tap can't close it before this.
  static const _closeGuard = Duration(milliseconds: 600);

  final _chip = GlobalKey<CoinChipState>();
  final _well = GlobalKey();
  final _jumps = ValueNotifier(0);
  late int _coins = widget.game.progress.value.coins - widget.coinsAdded;
  bool _armed = false;
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    widget.game.feedback
      ..play(Sfx.reward)
      ..haptic(HapticLevel.heavy);
    _timers
      ..add(
        Timer(_closeGuard, () {
          if (mounted) setState(() => _armed = true);
        }),
      )
      ..add(Timer(_flyDelay, _fly));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _jumps.value++;
      SemanticsService.sendAnnouncement(
        View.of(context),
        "You're a supporter! Thanks for supporting Parkour Rush! "
        '${formatCount(widget.coinsAdded)} coins added. Gold Climber is on, '
        'and every reward is instant.',
        Directionality.of(context),
      );
    });
  }

  void _fly() {
    if (!mounted || widget.coinsAdded <= 0) return;
    CoinFly.toChip(
      context,
      from: rectOf(_well),
      chip: _chip,
      commit: () {
        setState(() => _coins = widget.game.progress.value.coins);
        return widget.coinsAdded;
      },
    );
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _jumps.dispose();
    super.dispose();
  }

  void _close() {
    if (_armed) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _armed,
    child: AppDialog(
      foreground: const Align(
        alignment: Alignment.topCenter,
        child: SizedBox(height: 260, child: Confetti()),
      ),
      children: [
        const FittedBox(
          fit: BoxFit.scaleDown,
          child: OutlinedText(
            "YOU'RE A\nSUPPORTER!",
            size: 32,
            stroke: 5,
            color: Palette.uiGold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Thanks for supporting Parkour Rush!',
          textAlign: TextAlign.center,
          style: bodyTextStyle.copyWith(
            color: Palette.uiInk.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          key: _well,
          height: 112,
          child: ClimberPreview(
            look: goldLook,
            jumps: _jumps,
            scale: 1.8,
            background: Palette.creamDeep,
            radius: 18,
            border: false,
            sparkles: true,
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: CoinChip(key: _chip, coins: _coins),
        ),
        const SizedBox(height: 8),
        Text(
          'Gold Climber is on, and every reward is instant.',
          textAlign: TextAlign.center,
          maxLines: 2,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Palette.uiInk.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 20),
        ChunkyButton(
          label: "LET'S CLIMB!",
          semanticLabel: "Let's climb, close",
          big: true,
          onPressed: _close,
        ),
      ],
    ),
  );
}

/// Shows the thank-you popup a purchase completed later still owes, when
/// [context]'s screen is on top and no climb is on. Menu and shop call it
/// when they open and whenever [SupporterPack.celebrationDue] changes.
void showDueCelebration(BuildContext context, ParkourRushGame game) {
  final pack = game.pack;
  if (pack == null || !pack.celebrationDue.value) return;
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
  if (game.status.value.isLive || game.status.value == GameStatus.gameOver) {
    return;
  }
  pack.celebrationDue.value = false;
  showSupporterCelebration(context, game);
}
