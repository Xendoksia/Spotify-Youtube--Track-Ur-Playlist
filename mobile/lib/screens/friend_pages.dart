import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../data/errors.dart';
import '../data/friends.dart';
import '../data/plan.dart';
import '../data/stats.dart';
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../state/data_store.dart';
import '../theme/palette.dart';
import '../widgets/artwork_image.dart';
import '../widgets/cards.dart';
import '../widgets/format.dart';
import '../widgets/premium.dart';
import '../layouts/area.dart';
import '../layouts/layouts.dart';
import 'discover_screen.dart' show PreviewButton;

/// A face's color, the same for a person every time and on both apps (pages/Friends.tsx faceColor)
const _faces = [
  Color(0xFFC0587E), Color(0xFF4F8A5B), Color(0xFF7A63C9), Color(0xFFC78A3B), //
  Color(0xFF5A8FB8), Color(0xFFB4637A), Color(0xFF6A7BD1), Color(0xFF3F9E93),
];

Color faceColor(String id) {
  var sum = 0;
  for (final unit in id.codeUnits) {
    sum = (sum * 31 + unit) & 0xFFFFFFFF;
  }
  return _faces[sum % _faces.length];
}

/// A person's round face with their initial
class FriendFace extends StatelessWidget {
  final Person person;
  final double size;
  final Color? border;

  const FriendFace({super.key, required this.person, this.size = 44, this.border});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: faceColor(person.id),
      shape: BoxShape.circle,
      border: border == null ? null : Border.all(color: border!, width: 3),
    ),
    child: Text(
      person.initial,
      style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.w700),
    ),
  );
}

/// A score in a ring, filled as far as it goes
class ScoreRing extends StatelessWidget {
  final int score;
  final double size;

  const ScoreRing({super.key, required this.score, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final accent = Palette.of(context).chart;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: size,
            child: CircularProgressIndicator(
              value: score / 100,
              strokeWidth: size / 10,
              color: accent,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ),
          Text(
            '$score',
            style: TextStyle(fontSize: size * 0.32, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// The friends who play now first, then the one who played last, as the side list shows them
List<FriendRow> byLastPlayed(List<FriendRow> friends) => [...friends]
  ..sort((a, b) {
    if (a.live != b.live) return a.live ? -1 : 1;
    final at = a.playedAt, bt = b.playedAt;
    if (at == null || bt == null) return at == null ? (bt == null ? 0 : 1) : -1;
    return bt.compareTo(at);
  });

/// The friends list sliding in from the side of the Friends tab, over it, closed by a tap beside it or a swipe
Future<void> showFriendsPanel(BuildContext context, List<FriendRow> friends, ValueChanged<FriendRow> open) =>
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialog, _, _) => FriendsPanel(
        friends: friends,
        open: (friend) {
          Navigator.of(dialog).pop();
          open(friend);
        },
      ),
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    );

/// The side list: every friend with what they play now or last and the match
class FriendsPanel extends StatelessWidget {
  final List<FriendRow> friends;
  final ValueChanged<FriendRow> open;

  const FriendsPanel({super.key, required this.friends, required this.open});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final width = math.min(340.0, MediaQuery.sizeOf(context).width * 0.86);
    final sorted = byLastPlayed(friends);
    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        elevation: 12,
        child: SizedBox(
          width: width,
          height: double.infinity,
          child: SafeArea(
            left: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 6, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${context.t('social.friends_heading')} · ${context.number(friends.length)}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 16),
                    itemCount: friends.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: palette.border.withValues(alpha: 0.5)),
                    itemBuilder: (context, index) {
                      final friend = sorted[index];
                      final song = friend.song;
                      final when = friend.live
                          ? '● ${context.t('social.live')}'
                          : friend.playedAt == null
                          ? ''
                          : context.ago(friend.playedAt!);
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => open(friend),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          child: Row(
                            children: [
                              FriendFace(person: friend, size: 42),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      friend.displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    if (song != null)
                                      Text(
                                        '${song.name} · ${song.artist}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: palette.muted, fontSize: 13),
                                      )
                                    else
                                      Text(
                                        '@${friend.username}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: palette.muted, fontSize: 13),
                                      ),
                                    if (when.isNotEmpty)
                                      Text(
                                        when,
                                        style: TextStyle(
                                          color: friend.live ? palette.added : palette.muted,
                                          fontSize: 11,
                                          fontWeight: friend.live ? FontWeight.w700 : FontWeight.w400,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (friend.score != null) ...[
                                const SizedBox(width: 8),
                                ScoreRing(score: friend.score!, size: 38),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _heading(BuildContext context) =>
    TextStyle(color: Palette.of(context).muted, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1);

Widget _label(BuildContext context, String text) =>
    Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: groundLabel(text));

/// A section's label right on the page's ground, in the ground's ink (OnGround)
Widget groundLabel(String text) =>
    OnGround.builder(builder: (context) => Text(text.toUpperCase(), style: _heading(context)));

/// The rows of a card, a thin line between them
class _Rows extends StatelessWidget {
  final List<Widget> children;

  const _Rows({required this.children});

  @override
  Widget build(BuildContext context) {
    final line = Palette.of(context).border.withValues(alpha: 0.6);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Column(
          children: [
            for (final (index, child) in children.indexed)
              Container(
                decoration: index == 0
                    ? null
                    : BoxDecoration(
                        border: Border(top: BorderSide(color: line, width: 0.5)),
                      ),
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: child,
              ),
          ],
        ),
      ),
    );
  }
}

/// A name with a second line under it, taking the row's room
Widget _texts(BuildContext context, String title, String detail) => Expanded(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      if (detail.isNotEmpty)
        Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Palette.of(context).muted, fontSize: 12),
        ),
    ],
  ),
);

String _answerText(BuildContext context, String state) => context.t('social.answer.$state');

/// A notice of data/friends.dart notices, or a reaction, as a sentence
String noticeText(BuildContext context, (String, String, String) notice) {
  final (kind, name, song) = notice;
  final who = name.isEmpty ? context.t('social.someone') : name;
  return switch (kind) {
    'request' || 'accepted' => context.t('social.notice.$kind', {'name': who}),
    'reactions' => context.t('social.notice.reactions', {'count': name}),
    _ => context.t('social.notice.$kind', {'name': who, 'song': song}),
  };
}

/// The week's podium: the first three on steps, the second on the left, the rest below
class Podium extends StatelessWidget {
  final List<BoardRow> board;

  const Podium({super.key, required this.board});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    const gold = Color(0xFFE3B341);
    final dressed = LayoutArea.of(context) != classicLayout;
    final card = theme.cardTheme.color ?? theme.cardColor;
    final places = [for (final (index, row) in board.indexed) (index + 1, row)];
    final steps = [if (places.length > 1) places[1], places[0], if (places.length > 2) places[2]];
    Widget step((int, BoardRow) place) {
      final (rank, row) = place;
      final face = Person(id: row.id, username: '', displayName: row.displayName);
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (rank == 1) const Text('\u{1F451}', style: TextStyle(fontSize: 18)),
            Container(
              padding: const EdgeInsets.all(2),
              decoration: row.me
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: theme.colorScheme.primary, width: 2),
                    )
                  : null,
              child: row.me
                  ? CircleAvatar(
                      radius: rank == 1 ? 26 : 22,
                      backgroundColor: theme.colorScheme.primary,
                      child: Text(
                        face.initial,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    )
                  : FriendFace(person: face, size: rank == 1 ? 52 : 44),
            ),
            const SizedBox(height: 4),
            Text(
              row.me ? context.t('social.board.you') : row.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            Text(context.minutes(row.ms ~/ 60000), style: TextStyle(color: palette.muted, fontSize: 11)),
            const SizedBox(height: 6),
            Container(
              height: rank == 1
                  ? 96
                  : rank == 2
                  ? 70
                  : 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                // In a layout mixed from the layout's card, which its colors are made for
                color: rank == 1
                    ? Color.lerp(dressed ? card : theme.colorScheme.surface, gold, 0.22)
                    : dressed
                    ? Color.lerp(card, theme.colorScheme.onSurface, 0.1)
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(4)),
              ),
              child: Text(
                '$rank',
                style: TextStyle(
                  fontSize: rank == 1 ? 28 : 22,
                  fontWeight: FontWeight.w800,
                  color: rank == 1 ? gold : palette.muted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (index, place) in steps.indexed) ...[if (index > 0) const SizedBox(width: 8), step(place)],
              ],
            ),
            for (final (rank, row) in places.skip(3).take(5))
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: palette.border, width: 0.5)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$rank · ${row.me ? context.t('social.board.you') : row.displayName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: row.me ? FontWeight.w700 : null),
                      ),
                    ),
                    Text(context.minutes(row.ms ~/ 60000), style: TextStyle(color: palette.muted, fontSize: 13)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The song and the artist the friends played most this week, or [lastWeek] last week
class WeekCards extends StatelessWidget {
  final WeekTop top;
  final bool lastWeek;

  const WeekCards({super.key, required this.top, this.lastWeek = false});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    Widget card(String label, Widget picture, String title, String detail) => Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(color: palette.chart, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8),
              ),
              const SizedBox(height: 8),
              picture,
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
    String by(int people, int plays) => context.t(people == 1 ? 'social.week.by_one' : 'social.week.by', {
      'people': context.number(people),
      'plays': context.number(plays),
    });
    return LayoutBuilder(
      builder: (context, box) {
        final size = (box.maxWidth - 10) / 2 - 24;
        final song = top.song;
        final artist = top.artist;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (song != null)
                card(
                  context.t(lastWeek ? 'social.week.song_last' : 'social.week.song'),
                  ArtworkImage.cover(artist: song.artist, album: '', name: song.name, size: size, corner: 10),
                  song.name,
                  '${song.artist} · ${by(top.songPeople, top.songPlays)}',
                ),
              if (song != null && artist != null) const SizedBox(width: 10),
              if (artist != null)
                card(
                  context.t(lastWeek ? 'social.week.artist_last' : 'social.week.artist'),
                  ArtworkImage.artist(artist: artist, size: size),
                  artist,
                  by(top.artistPeople, top.artistPlays),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The last reactions friends sent to the user side by side, as the desktop app's friend-reactions: each song's cover
/// with the friend's face and the reaction on its corner, the song, who sent it and when under it. The strip runs on
/// to the screen's edges, its first card in line with the page, and a card opens its friend's page ([open]).
class ReactionStrip extends StatelessWidget {
  final List<Reaction> reactions;
  final Map<String, String> names;
  final ValueChanged<String>? open;

  const ReactionStrip({super.key, required this.reactions, required this.names, this.open});

  @override
  Widget build(BuildContext context) {
    final edge = pagePadding(context).left;
    return _Bleed(
      edge: edge,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: edge),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, reaction) in reactions.indexed) ...[
              if (index > 0) const SizedBox(width: 10),
              _ReactionTile(
                reaction: reaction,
                name: names[reaction.from] ?? '',
                onTap: open == null ? null : () => open!(reaction.from),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Its child [edge] wider on both sides than the room it is given, out over the page's margins, as tall as the child
class _Bleed extends SingleChildRenderObjectWidget {
  final double edge;

  const _Bleed({required this.edge, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBleed(edge);

  @override
  void updateRenderObject(BuildContext context, _RenderBleed renderObject) => renderObject.edge = edge;
}

class _RenderBleed extends RenderProxyBox {
  _RenderBleed(this._edge);

  double _edge;

  set edge(double value) {
    if (value == _edge) return;
    _edge = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    child!.layout(BoxConstraints.tightFor(width: width + _edge * 2), parentUsesSize: true);
    size = constraints.constrain(Size(width, child!.size.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) => context.paintChild(child!, offset.translate(-_edge, 0));

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: Offset(-_edge, 0),
    position: position,
    hitTest: (result, transformed) => child!.hitTest(result, position: transformed),
  );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.translateByDouble(-_edge, 0, 0, 1);
}

class _ReactionTile extends StatelessWidget {
  final Reaction reaction;
  final String name;
  final VoidCallback? onTap;

  const _ReactionTile({required this.reaction, required this.name, this.onTap});

  static const width = 136.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final who = name.isEmpty ? context.t('social.someone') : name;
    final when = reaction.at == null ? '' : context.ago(reaction.at!);
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          customBorder: theme.cardTheme.shape,
          onTap: onTap,
          child: Semantics(
            label: [noticeText(context, (reaction.kind, name, reaction.song)), if (when.isNotEmpty) when].join(', '),
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        ArtworkImage.cover(
                          artist: reaction.artist,
                          album: '',
                          name: reaction.song,
                          size: width - 16,
                          corner: 10,
                        ),
                        // A dark chip on the cover, the friend's face and the reaction: the same over every
                        // layout's card, whatever its ground
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(3, 3, 8, 3),
                            decoration: BoxDecoration(
                              color: const Color(0x99000000),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FriendFace(
                                  person: Person(id: reaction.from, username: '', displayName: name),
                                  size: 24,
                                ),
                                const SizedBox(width: 5),
                                Text(reactionIcons[reaction.kind] ?? '', style: const TextStyle(fontSize: 13, height: 1.15)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      reaction.song,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      who,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.muted),
                    ),
                    if (when.isNotEmpty)
                      Text(
                        when,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: palette.muted),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ready made reactions to a friend's song, each sent once and taken back with a second tap
class _ReactRow extends StatefulWidget {
  final Friends friends;
  final String id;
  final FriendSong song;

  const _ReactRow({super.key, required this.friends, required this.id, required this.song});

  @override
  State<_ReactRow> createState() => _ReactRowState();
}

class _ReactRowState extends State<_ReactRow> {
  var _sent = <String>[];

  @override
  void initState() {
    super.initState();
    widget.friends.sentTo(widget.id, songKey(widget.song)).then((sent) {
      if (mounted) setState(() => _sent = sent);
    }, onError: (_) {});
  }

  var _busy = false;

  // Lit at once and set by the answer, taps while it is on its way are let go so one is not undone by the next
  Future<void> _toggle(String kind) async {
    if (_busy) return;
    final before = _sent;
    setState(() {
      _busy = true;
      _sent = before.contains(kind) ? before.where((item) => item != kind).toList() : [...before, kind];
    });
    final sent = await widget.friends.react(widget.id, kind, widget.song).catchError((_) => before);
    if (mounted) {
      setState(() {
        _sent = sent;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            '${context.t('social.react')} · ${widget.song.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
        ),
        for (final kind in reactionKinds)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Tooltip(
              message: context.t('social.react.$kind'),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _toggle(kind),
                child: Container(
                  width: 48,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _sent.contains(kind) ? palette.chart : palette.border),
                    color: _sent.contains(kind)
                        ? Color.lerp(theme.colorScheme.surface, palette.chart, 0.18)
                        : theme.colorScheme.surface,
                  ),
                  child: Semantics(
                    button: true,
                    selected: _sent.contains(kind),
                    label: context.t('social.react.$kind'),
                    child: Text(reactionIcons[kind]!, style: const TextStyle(fontSize: 18)),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Finding people by username, the requests to and from the user, and the user's own username
class AddFriendsScreen extends StatefulWidget {
  final String username;
  final FriendsOverview overview;
  final bool full;
  final Friends? friends;

  /// The requests to and from the user instead of finding people (the tab's requests button)
  final bool requests;

  const AddFriendsScreen({
    super.key,
    required this.username,
    required this.overview,
    required this.full,
    this.friends,
    this.requests = false,
  });

  @override
  State<AddFriendsScreen> createState() => _AddFriendsScreenState();
}

class _AddFriendsScreenState extends State<AddFriendsScreen> {
  late final _friends = widget.friends ?? Friends();
  final _query = TextEditingController();
  late var _overview = widget.overview;
  late var _full = widget.full;
  Timer? _waiting;
  List<(Person, String)>? _found;
  (String, bool)? _message;

  @override
  void dispose() {
    _waiting?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _waiting?.cancel();
    if (cleanUsernameLength(text) < 2) {
      setState(() => _found = null);
      return;
    }
    _waiting = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    final text = _query.text;
    final found = await _friends.search(text).catchError((_) => <(Person, String)>[]);
    if (mounted && text == _query.text) setState(() => _found = found);
  }

  Future<void> _after(Future<String> action) async {
    String state;
    try {
      state = await action;
    } catch (error) {
      if (mounted) setState(() => _message = (context.t('social.failed', {'error': context.reason(error)}), false));
      return;
    }
    final overview = await _friends.overview().catchError((_) => _overview);
    if (!mounted) return;
    final limit = AppScope.read(context).limits.friends;
    setState(() {
      _message = (_answerText(context, state), state == 'sent' || state == 'accepted');
      _overview = overview;
      _full = limit != null && overview.taken >= limit;
    });
    if (_query.text.isNotEmpty) await _search();
  }

  Future<void> _block(Person person) async {
    final yes = await _confirm(
      context,
      context.t('social.block'),
      context.t('social.block.confirm', {'name': person.displayName}),
    );
    if (!yes) return;
    await _after(_friends.block(person.id).then((_) => 'declined'));
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final requests = widget.requests;
    return PopScope(
      canPop: true,
      child: Scaffold(
        appBar: AppBar(title: Text(context.t(requests ? 'social.requests' : 'social.add'))),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            if (requests && _overview.incoming.isEmpty && _overview.sent.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  context.t('social.requests.none'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.muted),
                ),
              ),
            if (requests && _message != null)
              Text(_message!.$1, style: TextStyle(color: _message!.$2 ? palette.added : palette.removed)),
            if (!requests) ...[
              OnGround(
                child: TextField(
                  controller: _query,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: context.t('social.search.label'),
                    prefixIcon: const Icon(Icons.search),
                    prefixText: '@',
                  ),
                  onChanged: _typed,
                ),
              ),
              if (_message case (final text, final good)) ...[
                const SizedBox(height: 10),
                Text(text, style: TextStyle(color: good ? palette.added : palette.removed)),
              ],
              if (_found case final found?) ...[
                const SizedBox(height: 12),
                found.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(context.t('social.search.none'), style: TextStyle(color: palette.muted)),
                      )
                    : _Rows(
                        children: [
                          for (final (person, state) in found)
                            Row(
                              children: [
                                FriendFace(person: person),
                                const SizedBox(width: 12),
                                _texts(context, person.displayName, '@${person.username}'),
                                const SizedBox(width: 8),
                                switch (state) {
                                  'none' => FilledButton.icon(
                                    onPressed: _full ? null : () => _after(_friends.request(person.username)),
                                    icon: const Icon(Icons.person_add_alt_1, size: 18),
                                    label: Text(context.t('social.action.add')),
                                  ),
                                  'received' => FilledButton(
                                    onPressed: () => _after(_friends.answer(person.id, true)),
                                    child: Text(context.t('social.accept')),
                                  ),
                                  'sent' => Text(
                                    context.t('social.state.sent'),
                                    style: TextStyle(color: palette.muted),
                                  ),
                                  _ => Text(context.t('social.state.friend'), style: TextStyle(color: palette.muted)),
                                },
                              ],
                            ),
                        ],
                      ),
              ],
              const SizedBox(height: 8),
              OnGround.builder(
                builder: (context) =>
                    Text(context.t('social.search.hint'), style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
              ),
              if (_full) ...[
                const SizedBox(height: 12),
                PremiumLock(text: context.t('social.full'), feature: 'friends'),
              ],
            ],
            if (requests && _overview.incoming.isNotEmpty) ...[
              _label(context, '${context.t('social.incoming')} · ${_overview.incoming.length}'),
              _Rows(
                children: [
                  for (final (person, since) in _overview.incoming)
                    Column(
                      children: [
                        Row(
                          children: [
                            FriendFace(person: person),
                            const SizedBox(width: 12),
                            _texts(
                              context,
                              person.displayName,
                              '@${person.username}${since == null ? '' : ' · ${context.ago(since)}'}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                onPressed: () => _after(_friends.answer(person.id, true)),
                                child: Text(context.t('social.accept')),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _after(_friends.answer(person.id, false)),
                                child: Text(context.t('social.decline')),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              tooltip: context.t('social.block'),
                              onPressed: () => _block(person),
                              icon: const Icon(Icons.block, size: 18),
                            ),
                          ],
                        ),
                      ],
                    ),
                ],
              ),
            ],
            if (requests && _overview.sent.isNotEmpty) ...[
              _label(context, '${context.t('social.outgoing')} · ${_overview.sent.length}'),
              _Rows(
                children: [
                  for (final person in _overview.sent)
                    Row(
                      children: [
                        FriendFace(person: person, size: 40),
                        const SizedBox(width: 12),
                        _texts(context, person.displayName, context.t('social.waiting')),
                        OutlinedButton(
                          onPressed: () => _after(_friends.remove(person.id).then((_) => 'declined')),
                          child: Text(context.t('social.take_back')),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            if (!requests) const SizedBox(height: 18),
            if (!requests)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.t('social.your_name'), style: TextStyle(color: palette.muted, fontSize: 12)),
                            Text(
                              '@${widget.username}',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              context.t('social.your_name.hint'),
                              style: TextStyle(color: palette.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: context.t('social.copy'),
                        icon: const Icon(Icons.copy),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: '@${widget.username}'));
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(context.t('social.copied'))));
                        },
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// How long what was typed is as a username, for the two letters a search needs
int cleanUsernameLength(String text) => text.trim().replaceAll(RegExp(r'^@+'), '').length;

Future<bool> _confirm(BuildContext context, String title, String message) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        // One above the other across the dialog, as the long action does not fit beside Cancel on a phone
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(title)),
              const SizedBox(height: 4),
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(context.t('social.cancel'))),
            ],
          ),
        ],
      ),
    ) ??
    false;

/// The periods a friend is compared on, the locked ones opening the offer page
class _Periods extends StatelessWidget {
  final String chosen;
  final ValueChanged<String> onChosen;

  const _Periods({required this.chosen, required this.onChosen});

  @override
  Widget build(BuildContext context) {
    final allowed = AppScope.of(context).limits.friendPeriods;
    return SegmentedButton<String>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        for (final period in friendPeriods)
          ButtonSegment(
            value: period,
            icon: allowed.contains(period) ? null : const Icon(Icons.lock_outline, size: 14),
            // Shrunk rather than cut where the lock and the word do not fit, as Month on a phone
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(context.t('period.$period'), maxLines: 1, softWrap: false),
            ),
          ),
      ],
      selected: {chosen},
      onSelectionChanged: (picked) => allowed.contains(picked.first) ? onChosen(picked.first) : openPremium('friends'),
    );
  }
}

/// A friend: what they play now, the match with them, their numbers and lists of a period, and what to find
/// through them
class FriendScreen extends StatefulWidget {
  final String id;
  final DataStore store;
  final Friends? friends;

  const FriendScreen({super.key, required this.id, required this.store, this.friends});

  @override
  State<FriendScreen> createState() => _FriendScreenState();
}

class _FriendScreenState extends State<FriendScreen> {
  late final _friends = widget.friends ?? Friends();
  var _period = 'week';
  FriendPage? _page;
  var _gone = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final page = await _friends.page(widget.id, _period, DateTime.now());
      if (mounted) {
        setState(() {
          _page = page;
          _gone = page == null;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = context.t('social.failed', {'error': context.reason(error)}));
    }
  }

  Future<void> _leave(bool block) async {
    final name = _page!.person.displayName;
    final yes = await _confirm(
      context,
      context.t(block ? 'social.block' : 'social.remove'),
      context.t(block ? 'social.block.confirm' : 'social.remove.confirm', {'name': name}),
    );
    if (!yes) return;
    await (block ? _friends.block(widget.id) : _friends.remove(widget.id));
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    return Scaffold(
      appBar: AppBar(title: Text(page?.person.displayName ?? '')),
      body: page == null
          ? Center(
              child: _error != null || _gone
                  ? MessageView(icon: Icons.person_off_outlined, text: _error ?? context.t('social.answer.not_found'))
                  : const CircularProgressIndicator(),
            )
          : RefreshIndicator(onRefresh: _load, child: _body(context, page)),
    );
  }

  Widget _body(BuildContext context, FriendPage page) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final plays = widget.store.plays;
    final myArtists = plays.expand(artistKeysOf).toSet();
    final myTracks = plays.map((play) => play.trackKey).toSet();
    final summary = page.summary;
    final match = page.match;
    final score = match?['score'] as int?;
    final names = [for (final name in match?['top_shared'] as List? ?? const []) '$name'];
    final shared = context.number(match?['shared'] as int? ?? 0);
    final discover = page.allTracks.where((track) => !myTracks.contains(track['k'])).take(10).toList();
    final first = page.recent.isEmpty ? null : page.recent.first;
    final target =
        page.now ??
        (first == null ? null : (name: '${first['n']}', artist: '${first['a']}', album: '${first['al'] ?? ''}'));
    final mayDiscover = AppScope.of(context).limits.friendDiscover;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Center(child: FriendFace(person: page.person, size: 88)),
        const SizedBox(height: 10),
        OnGround.builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                page.person.displayName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '@${page.person.username}${page.since == null ? '' : ' · ${context.t('social.since', {'date': context.dayMonth(page.since!)})}'}',
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.of(context).muted),
              ),
            ],
          ),
        ),
        if (page.now case final now?) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ArtworkImage.cover(artist: now.artist, album: now.album, name: now.name, size: 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '● ${context.t('social.now')}',
                          style: TextStyle(color: palette.added, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          now.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(now.artist, style: TextStyle(color: palette.muted, fontSize: 12)),
                      ],
                    ),
                  ),
                  PreviewButton(artist: now.artist, title: now.name),
                ],
              ),
            ),
          ),
        ],
        if (target != null) ...[
          const SizedBox(height: 10),
          OnGround(child: _ReactRow(key: ValueKey(songKey(target)), friends: _friends, id: widget.id, song: target)),
        ],
        if (score != null) ...[
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LayoutScreen(
                    child: CompareScreen(id: widget.id, name: page.person.displayName, friends: widget.friends)),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    ScoreRing(score: score, size: 72),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t('social.match.${matchBand(score)}'),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          Text(
                            names.isEmpty
                                ? context.t('social.match.count', {'count': shared})
                                : context.t('social.match.text', {
                                    'count': shared,
                                    'artists': names.take(2).join(context.t('social.and')),
                                  }),
                            style: TextStyle(color: palette.muted, fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${context.t('social.compare')} ›',
                            style: TextStyle(color: palette.chart, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Center(
          child: OnGround.builder(
            builder: (context) => _Periods(
              chosen: _period,
              onChosen: (period) {
                setState(() => _period = period);
                _load();
              },
            ),
          ),
        ),
        if (page.statsHidden)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              context.t('social.stats_hidden', {'name': page.person.displayName}),
              style: TextStyle(color: palette.muted),
            ),
          )
        else if (summary != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (value, label) in [
                (context.minutes(((summary['ms'] as num?) ?? 0) ~/ 60000), 'social.number.time'),
                (context.number((summary['plays'] as num?)?.toInt() ?? 0), 'social.number.plays'),
                (context.number((summary['artist_count'] as num?)?.toInt() ?? 0), 'social.number.artists'),
              ])
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                      child: Column(
                        children: [
                          FittedBox(
                            child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          ),
                          Text(context.t(label), style: TextStyle(color: palette.muted, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if ((summary['artists'] as List? ?? const []).isNotEmpty) ...[
            _label(context, context.t('social.top_artists')),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final artist in (summary['artists'] as List).take(5).cast<Map<String, dynamic>>())
                  Expanded(
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ArtworkImage.artist(artist: '${artist['n']}', size: 56),
                            if (myArtists.contains(artist['k']))
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Tooltip(
                                  message: context.t('social.shared_mark'),
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: palette.chart,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: theme.scaffoldBackgroundColor, width: 2),
                                    ),
                                    child: const Icon(Icons.check, size: 11, color: Colors.white),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${artist['n']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if ((summary['tracks'] as List? ?? const []).isNotEmpty) ...[
            _label(context, context.t('social.top_tracks')),
            _Rows(
              children: [
                for (final (index, track) in (summary['tracks'] as List).take(5).cast<Map<String, dynamic>>().indexed)
                  Row(
                    children: [
                      SizedBox(
                        width: 18,
                        child: Text(
                          '${index + 1}',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: palette.muted, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ArtworkImage.cover(artist: '${track['a']}', album: '', name: '${track['n']}', size: 42),
                      const SizedBox(width: 10),
                      _texts(
                        context,
                        '${track['n']}',
                        '${track['a']} · ${context.t('social.plays', {'count': context.number((track['p'] as num).toInt())})}',
                      ),
                      if (myTracks.contains(track['k']))
                        Text(context.t('social.shared_mark'), style: TextStyle(color: palette.chart, fontSize: 12)),
                    ],
                  ),
              ],
            ),
          ],
        ],
        if (page.recent.isNotEmpty) ...[
          _label(context, context.t('social.recent')),
          _Rows(
            children: [
              for (final play in page.recent.take(5))
                Row(
                  children: [
                    ArtworkImage.cover(
                      artist: '${play['a']}',
                      album: '${play['al'] ?? ''}',
                      name: '${play['n']}',
                      size: 40,
                    ),
                    const SizedBox(width: 10),
                    _texts(context, '${play['n']}', '${play['a']}'),
                    if (DateTime.tryParse('${play['at']}') case final at?)
                      Text(context.ago(at), style: TextStyle(color: palette.muted, fontSize: 12)),
                  ],
                ),
            ],
          ),
        ],
        if (discover.isNotEmpty && !page.statsHidden) ...[
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(context.t('social.discover'), style: _heading(context).copyWith(fontSize: 11)),
                  const SizedBox(height: 4),
                  Text(context.t('social.discover.title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  if (!mayDiscover) ...[
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                      child: Opacity(
                        opacity: 0.6,
                        child: Row(
                          children: [
                            for (final track in discover.take(4))
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ArtworkImage.cover(
                                  artist: '${track['a']}',
                                  album: '',
                                  name: '${track['n']}',
                                  size: 56,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    PremiumLock(text: context.t('social.discover.locked'), feature: 'friends'),
                  ] else
                    for (final track in discover)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            ArtworkImage.cover(artist: '${track['a']}', album: '', name: '${track['n']}', size: 42),
                            const SizedBox(width: 10),
                            _texts(
                              context,
                              '${track['n']}',
                              '${track['a']} · ${context.t('social.plays', {'count': context.number((track['p'] as num).toInt())})}',
                            ),
                            PreviewButton(artist: '${track['a']}', title: '${track['n']}'),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          children: [
            OutlinedButton(onPressed: () => _leave(false), child: Text(context.t('social.remove'))),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: palette.removed),
              onPressed: () => _leave(true),
              child: Text(context.t('social.block')),
            ),
          ],
        ),
      ],
    );
  }
}

/// The compare page: the score with its last weeks, how many artists are shared or only one's, both numbers side by
/// side, the shared artists with each one's plays, the shared songs and a few only one of them plays
class CompareScreen extends StatefulWidget {
  final String id;
  final String name;
  final Friends? friends;

  const CompareScreen({super.key, required this.id, required this.name, this.friends});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  late final _friends = widget.friends ?? Friends();
  var _period = 'week';
  Map<String, dynamic>? _found;
  List<int?> _line = const [];
  var _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    try {
      final found = await _friends.compare(widget.id, _period, now);
      final line = await _friends.matchLine(widget.id, now);
      if (mounted) {
        setState(() {
          _found = found;
          _line = line;
          _loaded = true;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loaded = true;
          _error = context.t('social.failed', {'error': context.reason(error)});
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final found = _found;
    final me = palette.chart;
    final them = const Color(0xFFD1477A);
    final known = _line.whereType<int>().toList();
    final change = known.length >= 2 && _line.isNotEmpty && _line.last != null
        ? known.last - known[known.length - 2]
        : 0;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('social.compare.title', {'name': widget.name}))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Center(
            child: OnGround.builder(
              builder: (context) => _Periods(
                chosen: _period,
                onChosen: (period) {
                  setState(() => _period = period);
                  _load();
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (!_loaded)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text(_error!, style: TextStyle(color: palette.removed))
          else if (found == null)
            MessageView(icon: Icons.compare_arrows, text: context.t('social.compare.empty'))
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    AspectRatio(
                      aspectRatio: 300 / 170,
                      child: CustomPaint(
                        painter: _VennPainter(me: me, them: them),
                        child: Row(
                          children: [
                            for (final (count, label, big) in [
                              (found['only_me'], 'social.compare.only_me_short', false),
                              (found['shared'], 'social.compare.shared_short', true),
                              (found['only_them'], 'social.compare.only_them_short', false),
                            ])
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${count ?? 0}',
                                      style: TextStyle(fontSize: big ? 32 : 22, fontWeight: FontWeight.w800),
                                    ),
                                    Text(
                                      context.t(label),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 11, fontWeight: big ? FontWeight.w600 : null),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (found['score'] case final int score) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        children: [
                          Text(context.t('social.compare.score'), style: TextStyle(color: palette.muted)),
                          Text('$score', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                          if (change != 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                context.t('social.compare.change', {'change': '${change > 0 ? '+' : ''}$change'}),
                                style: TextStyle(
                                  color: change > 0 ? palette.added : palette.muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (known.length >= 2) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 54,
                        width: double.infinity,
                        child: CustomPaint(painter: _LinePainter(_line, me)),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.t('social.compare.weeks_ago'),
                            style: TextStyle(color: palette.muted, fontSize: 10),
                          ),
                          Text(
                            context.t('social.compare.this_week'),
                            style: TextStyle(color: palette.muted, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (found['them'] == null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(context.t('social.compare.hidden'), style: TextStyle(color: palette.muted)),
              )
            else ...[
              _label(context, context.t('social.compare.side')),
              _SideBySide(
                me: found['me'] as Map<String, dynamic>,
                them: found['them'] as Map<String, dynamic>,
                meColor: me,
                themColor: them,
              ),
              if ((found['artists'] as List? ?? const []).isNotEmpty) ...[
                _label(context, context.t('social.compare.shared_artists')),
                _Mirror(artists: (found['artists'] as List).cast<Map<String, dynamic>>(), meColor: me, themColor: them),
              ],
              if ((found['tracks'] as List? ?? const []).isNotEmpty) ...[
                _label(context, context.t('social.compare.shared_tracks')),
                OnGround.builder(builder: (context) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (index, track) in (found['tracks'] as List).cast<Map<String, dynamic>>().indexed) ...[
                      if (index > 0) const SizedBox(width: 10),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ArtworkImage.cover(
                                artist: '${track['a']}',
                                album: '',
                                name: '${track['n']}',
                                size: box.maxWidth,
                                corner: 10,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${track['n']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                context.t('social.compare.both', {
                                  'me': context.number((track['me'] as num).toInt()),
                                  'them': context.number((track['them'] as num).toInt()),
                                }),
                                style: TextStyle(color: Palette.of(context).muted, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    for (var empty = (found['tracks'] as List).length; empty < 3; empty++) ...[
                      const SizedBox(width: 10),
                      const Expanded(child: SizedBox()),
                    ],
                  ],
                )),
              ],
              const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, (label, names, more, color)) in [
                      ('social.compare.only_me', found['only_me_names'], (found['only_me'] as int? ?? 0), me),
                      ('social.compare.only_them', found['only_them_names'], (found['only_them'] as int? ?? 0), them),
                    ].indexed) ...[
                      if (index > 0) const SizedBox(width: 10),
                      Expanded(
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.t(label),
                                  style: TextStyle(
                                    color: color,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                // None of their own: a dash, so the card does not look unfinished
                                if (more == 0) Text('—', style: TextStyle(color: palette.muted)),
                                for (final name in names as List? ?? const [])
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text('$name', maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ),
                                if (more - (names ?? const []).length > 0)
                                  Text(
                                    context.t('social.compare.more', {
                                      'count': context.number(more - (names ?? const []).length),
                                    }),
                                    style: TextStyle(color: palette.muted, fontSize: 12),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            OnGround.builder(
              builder: (context) => Text(
                context.t('social.compare.how'),
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.of(context).muted, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Both totals in a row each, the user's bar growing left and the friend's right
class _SideBySide extends StatelessWidget {
  final Map<String, dynamic> me;
  final Map<String, dynamic> them;
  final Color meColor;
  final Color themColor;

  const _SideBySide({required this.me, required this.them, required this.meColor, required this.themColor});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final track = Theme.of(context).colorScheme.surfaceContainerHighest;
    final rows = [
      ('social.number.time', ((me['ms'] as num?) ?? 0).toInt(), ((them['ms'] as num?) ?? 0).toInt(), true),
      ('social.number.plays', ((me['plays'] as num?) ?? 0).toInt(), ((them['plays'] as num?) ?? 0).toInt(), false),
      (
        'social.number.artists',
        ((me['artists'] as num?) ?? 0).toInt(),
        ((them['artists'] as num?) ?? 0).toInt(),
        false,
      ),
    ];
    String show(int value, bool time) => time ? context.minutes(value ~/ 60000) : context.number(value);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            for (final (label, mine, theirs, time) in rows) ...[
              Row(
                children: [
                  Text(show(mine, time), style: const TextStyle(fontWeight: FontWeight.w700)),
                  Expanded(
                    child: Text(
                      context.t(label),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                  ),
                  Text(show(theirs, time), style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Expanded(
                    child: _Bar(
                      share: mine / math.max(1, math.max(mine, theirs)),
                      color: meColor,
                      back: track,
                      right: true,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _Bar(share: theirs / math.max(1, math.max(mine, theirs)), color: themColor, back: track),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double share;
  final Color color;
  final Color back;
  final bool right;

  const _Bar({required this.share, required this.color, required this.back, this.right = false});

  @override
  Widget build(BuildContext context) => Container(
    height: 8,
    decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(4)),
    alignment: right ? Alignment.centerRight : Alignment.centerLeft,
    child: FractionallySizedBox(
      widthFactor: share.clamp(0.0, 1.0),
      child: Container(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
      ),
    ),
  );
}

/// The shared artists with each one's plays, the user's bar to the left of the photo and the friend's to the right
class _Mirror extends StatelessWidget {
  final List<Map<String, dynamic>> artists;
  final Color meColor;
  final Color themColor;

  const _Mirror({required this.artists, required this.meColor, required this.themColor});

  @override
  Widget build(BuildContext context) {
    final track = Theme.of(context).colorScheme.surfaceContainerHighest;
    final most = artists.fold<num>(1, (top, a) => math.max(top, math.max(a['me'] as num, a['them'] as num)));
    return _Rows(
      children: [
        for (final artist in artists)
          Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '${(artist['me'] as num).toInt()}',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: meColor, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Bar(share: (artist['me'] as num) / most, color: meColor, back: track, right: true),
              ),
              SizedBox(
                width: 88,
                child: Column(
                  children: [
                    ArtworkImage.artist(artist: '${artist['n']}', size: 40),
                    const SizedBox(height: 3),
                    Text(
                      '${artist['n']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _Bar(share: (artist['them'] as num) / most, color: themColor, back: track),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 28,
                child: Text(
                  '${(artist['them'] as num).toInt()}',
                  style: TextStyle(color: themColor, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Two overlapping circles: the user's artists and the friend's
class _VennPainter extends CustomPainter {
  final Color me;
  final Color them;

  _VennPainter({required this.me, required this.them});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 300;
    for (final (x, color) in [(112.0, me), (188.0, them)]) {
      final center = Offset(x * scale, 85 * scale);
      canvas.drawCircle(center, 78 * scale, Paint()..color = color.withValues(alpha: 0.4));
      canvas.drawCircle(
        center,
        78 * scale,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_VennPainter old) => old.me != me || old.them != them;
}

/// The score of the last weeks as a line, the weeks either has no summary for left out
class _LinePainter extends CustomPainter {
  final List<int?> line;
  final Color color;

  _LinePainter(this.line, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / math.max(1, line.length - 1);
    final points = [
      for (final (index, score) in line.indexed)
        if (score != null) Offset(index * step, size.height - 6 - score / 100 * (size.height - 12)),
    ];
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(points.last, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.line != line || old.color != color;
}

/// Blocked people, unblocked from the friends settings
class BlockedCard extends StatefulWidget {
  const BlockedCard({super.key});

  @override
  State<BlockedCard> createState() => _BlockedCardState();
}

class _BlockedCardState extends State<BlockedCard> {
  final _friends = Friends();
  List<Person>? _people;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final people = await _friends.blocked().catchError((_) => <Person>[]);
    if (mounted) setState(() => _people = people);
  }

  @override
  Widget build(BuildContext context) {
    final people = _people;
    if (people == null) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(context, context.t('social.blocked')),
        if (people.isEmpty)
          Text(context.t('social.blocked.none'), style: TextStyle(color: Palette.of(context).muted))
        else
          _Rows(
            children: [
              for (final person in people)
                Row(
                  children: [
                    FriendFace(person: person, size: 36),
                    const SizedBox(width: 12),
                    _texts(
                      context,
                      person.displayName.isEmpty ? context.t('social.someone') : person.displayName,
                      person.username.isEmpty ? '' : '@${person.username}',
                    ),
                    OutlinedButton(
                      onPressed: () => _friends.unblock(person.id).then((_) => _load()),
                      child: Text(context.t('social.unblock')),
                    ),
                  ],
                ),
            ],
          ),
      ],
    );
  }
}
