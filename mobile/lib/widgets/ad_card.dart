import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../data/ads.dart';
import '../data/plan.dart';
import '../l10n/strings.dart';
import '../theme/palette.dart';
import 'cards.dart';

/// One of the free plan's ads (data/ads.dart), in the layout's own card with "Ad" on top and a way to remove it with
/// Premium. Nothing shows, not even the gap above it, until an ad has loaded
class AdCard extends StatelessWidget {
  /// The place, which keeps its own ad
  final String slot;

  /// The room above the card, left out with it while there is no ad
  final Widget gap;

  const AdCard({super.key, required this.slot, required this.gap});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Ads.instance,
        builder: (context, _) {
          if (!Ads.instance.allowed) return const SizedBox.shrink();
          final ad = Ads.instance.ad(slot);
          final card = SectionCard(
            title: context.t('ads.label'),
            trailing: TextButton(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => openPremium('ads'),
              child: Text(context.t('ads.remove')),
            ),
            child: _AdBody(slot: slot, ad: ad),
          );
          // Built hidden before the first ad, so the card's colors are known when one is asked for
          if (ad == null) return Offstage(child: card);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [gap, card]);
        },
      );
}

class _AdBody extends StatefulWidget {
  final String slot;
  final NativeAd? ad;

  const _AdBody({required this.slot, required this.ad});

  @override
  State<_AdBody> createState() => _AdBodyState();
}

class _AdBodyState extends State<_AdBody> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The app's own card colors rather than a layout's, whose grounds a native view cannot draw: on a layout the ad
    // stands as a plain panel inside its card
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final look = (
      ground: theme.cardTheme.color ?? scheme.surfaceContainer,
      text: scheme.onSurface,
      soft: Palette.of(context).muted,
      button: scheme.primary,
      onButton: scheme.onPrimary,
    );
    // Asked after the frame, as the answer rebuilds the card
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Ads.instance.want(widget.slot, look);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad;
    // The small template's own height, the least Google asks for
    return SizedBox(height: 90, child: ad == null ? null : AdWidget(key: ObjectKey(ad), ad: ad));
  }
}
