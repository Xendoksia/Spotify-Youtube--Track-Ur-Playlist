import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../data/ads.dart';
import '../data/plan.dart';
import '../l10n/strings.dart';
import '../theme/palette.dart';
import 'cards.dart';

/// The free plan's ad among the statistics (data/ads.dart), in the layout's own card with "Ad" on top and a way to
/// remove it with Premium. Nothing shows, not even the gap above it, until an ad has loaded
class AdCard extends StatelessWidget {
  /// The room above the card, left out with it while there is no ad
  final Widget gap;

  const AdCard({super.key, required this.gap});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Ads.instance,
        builder: (context, _) {
          if (!Ads.instance.allowed) return const SizedBox.shrink();
          final ad = Ads.instance.ad;
          final card = SectionCard(
            title: context.t('ads.label'),
            trailing: TextButton(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => openPremium('ads'),
              child: Text(context.t('ads.remove')),
            ),
            child: _AdBody(ad: ad),
          );
          // Built hidden before the first ad, so the card's colors are known when one is asked for
          if (ad == null) return Offstage(child: card);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [gap, card]);
        },
      );
}

class _AdBody extends StatefulWidget {
  final NativeAd? ad;

  const _AdBody({required this.ad});

  @override
  State<_AdBody> createState() => _AdBodyState();
}

class _AdBodyState extends State<_AdBody> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scheme = Theme.of(context).colorScheme;
    final text = DefaultTextStyle.of(context).style.color ?? scheme.onSurface;
    final look = (text: text, soft: Palette.of(context).muted, button: scheme.primary, onButton: scheme.onPrimary);
    // Asked after the frame, as the answer rebuilds the card
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Ads.instance.want(look);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad;
    // The small template's height, which Google asks to keep between 90 and 200
    return SizedBox(height: 110, child: ad == null ? null : AdWidget(key: ObjectKey(ad), ad: ad));
  }
}
