import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/memories.dart';
import '../../data/models.dart';
import '../../data/mood.dart';
import '../../data/stats.dart';
import '../../l10n/strings.dart';
import '../../state/app_controller.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/cards.dart';
import '../../widgets/format.dart';
import 'day_screen.dart';
import 'detail_screen.dart';

/// The words the memories are told in, in the app's language
MemoryTexts memoryTexts(BuildContext context) => MemoryTexts(
      t: context.t,
      number: context.number,
      monthName: (month) => context.dateFormat('MMMM').format(DateTime(2000, month)),
    );

/// The memory card at the top of the statistics, as the desktop app's MemoryCard (data/memories.dart): closed to a
/// strip until opened, then one memory at a time with arrows between them, its day's page or its artist's page a
/// tap away, and hidden for the day on asking
class MemoryCard extends StatefulWidget {
  final DataStore store;

  /// The plays the plan reaches
  final List<Play> all;

  const MemoryCard({super.key, required this.store, required this.all});

  @override
  State<MemoryCard> createState() => _MemoryCardState();
}

class _MemoryCardState extends State<MemoryCard> {
  /// The day the memories were hidden on: hidden for the day, back the next
  static const _hiddenKey = 'MEMORIES_HIDDEN';
  String? _hidden;
  var _open = false;
  var _index = 0;

  /// The memories worked out last, with what they were worked out from
  (List<Play>, String, String, List<Memory>)? _kept;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _hidden = prefs.getString(_hiddenKey));
    }, onError: (_) {});
  }

  Future<void> _hide(String? day) async {
    setState(() {
      _hidden = day;
      if (day == null) _open = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (day == null) {
        await prefs.remove(_hiddenKey);
      } else {
        await prefs.setString(_hiddenKey, day);
      }
    } catch (_) {}
  }

  List<Memory> _memories(BuildContext context, String today) {
    final language = AppScope.of(context).language;
    final kept = _kept;
    if (kept != null && identical(kept.$1, widget.all) && kept.$2 == today && kept.$3 == language) return kept.$4;
    final found = memoriesOf(widget.all, DateTime.now(), memoryTexts(context));
    _kept = (widget.all, today, language, found);
    return found;
  }

  /// The card with the room under it, nothing at all on a day without memories
  @override
  Widget build(BuildContext context) {
    final card = _card(context);
    return card == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 12), child: card);
  }

  Widget? _card(BuildContext context) {
    final now = DateTime.now();
    final today = '${now.year}-${now.month}-${now.day}';
    final items = _memories(context, today);
    if (items.isEmpty) return null;
    final palette = Palette.of(context);
    final accent = MoodColor.of(context) ?? Theme.of(context).colorScheme.primary;
    if (_hidden == today) {
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(child: Text(context.t('memory.hidden'), style: TextStyle(color: palette.muted, fontSize: 13))),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: accent),
              onPressed: () => _hide(null),
              child: Text(context.t('memory.undo'), style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }
    if (!_open) return _strip(context, items, accent);
    final at = _index.clamp(0, items.length - 1);
    final memory = items[at];
    return SectionCard(
      title: memory.label,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // A single memory needs no count and no arrows
          if (items.length > 1) Text('${at + 1} / ${items.length}', style: TextStyle(color: palette.muted, fontSize: 12)),
          IconButton(
            tooltip: context.t('memory.close'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.keyboard_arrow_up, color: palette.muted),
            onPressed: () => setState(() => _open = false),
          ),
        ],
      ),
      child: _Rise(
        key: ValueKey(at),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _covers(memory, big: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(memory.date, style: TextStyle(color: palette.muted, fontSize: 13)),
                      Text(memory.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.2)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(memory.text),
            const SizedBox(height: 12),
            Row(
              children: [
                // The two buttons go under each other when the row is too narrow for both beside the arrows
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: accent.computeLuminance() > 0.45 ? Colors.black : Colors.white,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => memory.kind == 'day'
                            ? Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => DayScreen(store: widget.store, day: memory.day!, months: memory.months),
                              ))
                            : openDetail(context, widget.store, DetailTarget.artist(memory.artist!)),
                        child: Text(memory.action),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: palette.muted, visualDensity: VisualDensity.compact),
                        onPressed: () => _hide(today),
                        child: Text(context.t('memory.hide'), style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
                if (items.length > 1) ...[
                  const SizedBox(width: 4),
                  IconButton.outlined(
                    tooltip: context.t('memory.previous'),
                    visualDensity: VisualDensity.compact,
                    onPressed: at == 0 ? null : () => setState(() => _index = at - 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  IconButton.outlined(
                    tooltip: context.t('memory.next'),
                    visualDensity: VisualDensity.compact,
                    onPressed: at == items.length - 1 ? null : () => setState(() => _index = at + 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _strip(BuildContext context, List<Memory> items, Color accent) {
    final palette = Palette.of(context);
    final first = items.first;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _open = true),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              _covers(first, big: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      items.length == 1
                          ? context.t('memory.strip.one')
                          : context.t('memory.strip.many', {'count': context.number(items.length)}),
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                    Text(first.strip,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(context.t('memory.look'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    Icon(Icons.keyboard_arrow_down, size: 18, color: accent),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The day's three most played covers fanned out, the first in front, or the artist's photo
  Widget _covers(Memory memory, {required bool big}) {
    if (memory.kind == 'artist') return ArtworkImage.artist(artist: memory.artist!, size: big ? 72 : 40);
    final size = big ? 64.0 : 36.0;
    final step = big ? 18.0 : 5.0;
    final covers = memory.covers;
    return SizedBox(
      width: size + step * 2,
      height: size + (big ? 8 : 4),
      child: Stack(
        children: [
          for (var index = covers.length - 1; index >= 0; index--)
            Positioned(
              left: step * index,
              top: (big ? 4.0 : 2.0) * (2 - index),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(big ? 8 : 6),
                  boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 1))],
                ),
                child: ArtworkImage.cover(
                  artist: covers[index].artist,
                  album: covers[index].album,
                  name: covers[index].name,
                  size: size,
                  corner: big ? 8 : 6,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The memory coming in: a short fade and lift, its height not animated
class _Rise extends StatelessWidget {
  final Widget child;

  const _Rise({super.key, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 240),
        curve: const Cubic(0.16, 1, 0.3, 1),
        child: child,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(offset: Offset(0, -6 * (1 - value)), child: child),
        ),
      );
}
