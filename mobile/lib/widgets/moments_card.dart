import 'package:flutter/material.dart';

import '../data/moments.dart';
import '../data/models.dart';
import '../data/stats.dart';
import '../l10n/strings.dart';
import '../theme/palette.dart';
import 'cards.dart';
import 'format.dart';

/// One moment in words, as the desktop app's api/moments.py items
class MomentText {
  final MomentKind kind;
  final String label;
  final String title;
  final String detail;
  final String badge;

  const MomentText(this.kind, this.label, this.title, this.detail, this.badge);
}

List<MomentText> momentTexts(BuildContext context, List<Moment> moments) => [
      for (final moment in moments)
        switch (moment.kind) {
          MomentKind.milestone => MomentText(
              moment.kind,
              context.t('moments.milestone'),
              context.t('moments.milestone.${moment.type!.name}', {
                'count': context.number(moment.count),
                'artist': moment.artist.isEmpty ? moment.name : moment.artist,
                'track': moment.name,
              }),
              context.t('moments.milestone.when', {
                'date': '${moment.at!.day} ${context.dateFormat('MMMM').format(moment.at!)}',
              }),
              context.number(moment.count),
            ),
          MomentKind.discovery => MomentText(moment.kind, context.t('moments.discovery'), moment.name,
              context.t('moments.discovery.text', {'count': context.number(moment.count)}), ''),
          MomentKind.device => MomentText(
              moment.kind,
              context.t('moments.device'),
              context.t('moments.device.${moment.where}'),
              context.t('moments.device.text', {
                'share': context.t('stats.percent', {'value': context.number(moment.share)}),
                'plays': context.plays(moment.count),
              }),
              '',
            ),
        },
    ];

/// Each kind's color, as the desktop app's moment styles: amber, violet and blue
Color momentColor(MomentKind kind) => switch (kind) {
      MomentKind.milestone => const Color(0xFFD29922),
      MomentKind.discovery => const Color(0xFFA98BE8),
      MomentKind.device => const Color(0xFF58A6FF),
    };

/// The moments as rows: a round mark in the kind's color, its label, title and the line under it
class MomentRows extends StatelessWidget {
  final List<MomentText> items;

  const MomentRows({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, item) in items.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: momentColor(item.kind).withValues(alpha: 0.18), shape: BoxShape.circle),
                  child: Text(item.badge,
                      style: TextStyle(color: momentColor(item.kind), fontSize: 12, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.label.toUpperCase(),
                          style: TextStyle(
                              color: momentColor(item.kind), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
                      Text(item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      Text(item.detail, style: TextStyle(color: palette.muted, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Last week's moments on top of this week's statistics on Mondays, as the desktop app's MomentsCard: nothing when
/// nothing stood out
class MomentsCard extends StatelessWidget {
  final List<Play> all;
  final void Function(DateRange week) onShare;

  const MomentsCard({super.key, required this.all, required this.onShare});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    if (now.weekday != DateTime.monday) return const SizedBox.shrink();
    final week = periodRange(Period.week, 1, now);
    final items = momentTexts(context, momentsOf(all, week));
    if (items.isEmpty) return const SizedBox.shrink();
    final last = week.end.subtract(const Duration(days: 1));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        title: context.t('moments.title'),
        trailing: Text(
          '${context.dateFormat('d MMM').format(week.start)} – ${context.dateFormat('d MMM').format(last)}',
          style: TextStyle(color: Palette.of(context).muted, fontSize: 12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MomentRows(items: items),
            const SizedBox(height: 14),
            FilledButton(onPressed: () => onShare(week), child: Text(context.t('share.button'))),
          ],
        ),
      ),
    );
  }
}
