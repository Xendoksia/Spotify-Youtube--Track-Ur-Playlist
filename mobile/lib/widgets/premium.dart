/// The card that stands in for what opens with Premium, and the Premium card of the account page, as the desktop
/// app's components/Premium.tsx.
library;

import 'package:flutter/material.dart';

import '../data/plan.dart';
import '../l10n/strings.dart';
import '../theme/palette.dart';
import 'cards.dart';

/// Stands in for what opens with Premium: what it is, and the way to the Premium card
class PremiumLock extends StatelessWidget {
  final String text;

  /// The line of the offer page to mark (premiumLines)
  final String? feature;

  const PremiumLock({super.key, required this.text, this.feature});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.muted.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: palette.added.withValues(alpha: 0.18)),
            child: Icon(Icons.lock_outline, color: palette.added, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t('premium.lock.title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(text, style: TextStyle(color: palette.muted, fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: () => openPremium(feature), child: Text(context.t('premium.lock.more'))),
        ],
      ),
    );
  }
}

/// The account page's card: the plan, what Premium adds, and the way to it
class PlanCard extends StatelessWidget {
  final bool premium;

  const PlanCard({super.key, required this.premium});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SectionCard(
      title: context.t('premium.title'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t(premium ? 'premium.state.premium' : 'premium.state.free'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          for (final benefit in premiumBenefits)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check, size: 16, color: palette.added)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t('premium.benefit.$benefit'), style: const TextStyle(fontSize: 13))),
                ],
              ),
            ),
          if (!premium) ...[
            const SizedBox(height: 6),
            FilledButton(onPressed: null, child: Text(context.t('premium.upgrade'))),
            const SizedBox(height: 4),
            Text(context.t('premium.soon'), style: TextStyle(color: palette.muted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
