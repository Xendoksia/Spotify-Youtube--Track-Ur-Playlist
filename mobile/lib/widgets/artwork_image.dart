import 'dart:io' show File;
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../data/artwork.dart';
import '../data/cover_policy.dart';
import '../data/photo_credits.dart';
import '../layouts/fanzin.dart';
import '../layouts/kaset.dart';
import '../layouts/pixel.dart';
import '../theme/palette.dart';

/// A cover or artist photo found by Artwork; the name's first letter until it comes, or when there is none (also while
/// covers are turned off from afar, cover_policy.dart)
class ArtworkImage extends StatefulWidget {
  final Future<String?> Function(Artwork artwork) find;

  /// Which picture this is: the same for every image of it, so one already found shows at once
  final String which;

  /// Shown as its first letter in the placeholder
  final String name;
  final double size;

  /// Artists are round, covers square
  final bool round;

  /// Flies to the image with the same tag on the next page (a row's picture to its page's big one)
  final String? hero;

  /// The square's corners; by default rounded with its size
  final double? corner;

  /// Shown instead of the placeholder when the picture found cannot be loaded (a release's cover the Cover Art
  /// Archive does not give at the time stands in for its artist's photo)
  final Widget? fallback;

  /// The artist whose photo this is, told to a PhotoCreditScope above it for the credit under a saved slide
  final String? photoOf;

  /// Drawn faded (a friend's tile over its cover): the picture is drawn at this strength itself, as an Opacity over
  /// it would draw it apart first on every frame of a scroll
  final double opacity;

  const ArtworkImage({
    super.key,
    required this.find,
    required this.which,
    required this.name,
    this.size = 44,
    this.round = false,
    this.hero,
    this.corner,
    this.fallback,
    this.photoOf,
    this.opacity = 1,
  });

  /// With [artistFallback] the artist's photo stands in when the catalog has no cover for the song (a suggested song
  /// it does not have), as on the desktop app's Discover page
  ArtworkImage.cover(
      {Key? key,
      required String artist,
      required String album,
      required String name,
      double size = 44,
      String? hero,
      double? corner,
      bool artistFallback = false,
      double opacity = 1})
      : this(
            key: key,
            find: (a) async =>
                await a.cover(artist, album, name) ?? (artistFallback ? await a.artistPhoto(artist) : null),
            which: 'cover|$artist|$album|$name${artistFallback ? '|artist' : ''}',
            name: album.isNotEmpty ? album : name,
            size: size,
            hero: hero,
            corner: corner,
            opacity: opacity);

  ArtworkImage.album(
      {Key? key, required String artist, required String album, double size = 44, String? hero, double? corner})
      : this(
            key: key,
            find: (a) => a.albumCover(artist, album),
            which: 'album|$artist|$album',
            name: album,
            size: size,
            hero: hero,
            corner: corner);

  /// A YouTube video's thumbnail, from YouTube's public image address (no account or key), not while covers are off
  ArtworkImage.video({Key? key, required String id, required String name, double size = 44, double? corner})
      : this(
            key: key,
            find: (_) async => RegExp(r'^[\w-]{6,20}$').hasMatch(id) && CoverPolicy.instance.coversOn
                ? 'https://i.ytimg.com/vi/$id/mqdefault.jpg'
                : null,
            which: 'video|$id',
            name: name,
            size: size,
            corner: corner);

  /// Round, unless [round] is false for a photo cut to a rectangle of its own (the summary's ticket, magazine...)
  ArtworkImage.artist({Key? key, required String artist, double size = 44, String? hero, bool round = true})
      : this(
            key: key,
            find: (a) => a.artistPhoto(artist),
            which: 'artist|$artist',
            name: artist,
            size: size,
            round: round,
            corner: round ? null : 0,
            hero: hero,
            photoOf: artist);

  @override
  State<ArtworkImage> createState() => _ArtworkImageState();
}

class _ArtworkImageState extends State<ArtworkImage> {
  /// The addresses found while the app runs: a page's big picture shows from its first frame, while it flies in
  static final _found = <String, String?>{};

  String? _url;

  @override
  void initState() {
    super.initState();
    _find();
    CoverPolicy.instance.changes.addListener(_again);
  }

  @override
  void dispose() {
    CoverPolicy.instance.changes.removeListener(_again);
    super.dispose();
  }

  /// Covers turned off or on from afar: every picture looked up again, the ones found before forgotten
  void _again() {
    _found.clear();
    setState(() => _url = null);
    _find();
  }

  @override
  void didUpdateWidget(ArtworkImage old) {
    super.didUpdateWidget(old);
    if (old.which != widget.which) _find();
  }

  void _find() {
    final which = widget.which;
    _url = _found[which];
    if (_found.containsKey(which)) return;
    widget.find(Artwork.instance).then((url) {
      _found[which] = url;
      if (mounted && widget.which == which && url != null) setState(() => _url = url);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.photoOf case final artist?) PhotoCreditScope.of(context)?.add(artist);
    final palette = Palette.of(context);
    final placeholder = Container(
      color: palette.border,
      alignment: Alignment.center,
      child: Text(
        widget.name.trim().isEmpty ? '?' : widget.name.trim().characters.first.toUpperCase(),
        style: TextStyle(color: palette.muted, fontWeight: FontWeight.w600, fontSize: widget.size * 0.4),
      ),
    );
    final pixel = PixelColors.of(context);
    final faded = widget.opacity < 1 ? AlwaysStoppedAnimation(widget.opacity) : null;
    // Decoded at full size (the catalogs' are about 500 px) for small and big alike, so the big one is already in memory
    final image = _url == null
        ? (faded == null ? placeholder : Opacity(opacity: widget.opacity, child: placeholder))
        // A cover the music app gave, kept on the phone (Artwork's device covers)
        : _url!.startsWith('file://')
        ? Image.file(
            File(_url!.substring('file://'.length)),
            fit: BoxFit.cover,
            opacity: faded,
            errorBuilder: (_, _, _) => widget.fallback ?? placeholder,
          )
        : CachedNetworkImage(
            imageUrl: _url!,
            fit: BoxFit.cover,
            // Shown at once, a fade for every picture of a long list cost frames
            fadeInDuration: Duration.zero,
            fadeOutDuration: Duration.zero,
            imageBuilder: faded == null
                ? null
                : (_, provider) => Image(image: provider, fit: BoxFit.cover, opacity: faded, gaplessPlayback: true),
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => widget.fallback ?? placeholder,
          );
    final clipped = SizedBox.square(
      dimension: widget.size,
      child: widget.round
          ? ClipOval(child: image)
          // The Pixel layout leaves the picture as it is, square in its two pixel frame
          : pixel != null
          ? PixelFrame(width: widget.size >= 70 ? pixelBlock : 2, opacity: widget.opacity, child: image)
          : ClipRRect(borderRadius: BorderRadius.circular(widget.corner ?? widget.size * 0.12), child: image),
    );
    // The Zine layout frames the pictures of a list in ink, the picture as it is
    final zine = FanzinColors.of(context);
    if (zine != null && widget.size < 70) {
      final framed = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: zine.ink, width: 1.5),
          shape: widget.round ? BoxShape.circle : BoxShape.rectangle,
        ),
        child: clipped,
      );
      return widget.hero == null ? framed : Hero(tag: widget.hero!, child: framed);
    }
    // The Cassette layout sticks a list's small pictures on as tilted stickers with a white edge, the picture as it is
    final shown = KasetColors.of(context) != null && widget.size < 70
        ? Transform.rotate(
            angle: (widget.name.hashCode.isEven ? -4 : 3) * math.pi / 180,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: widget.round ? BoxShape.circle : BoxShape.rectangle,
                // A hard shadow, a blurred one under every sticker of a list held up the scrolling
                boxShadow: const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 1))],
              ),
              child: Padding(padding: const EdgeInsets.all(2), child: clipped),
            ),
          )
        : clipped;
    return widget.hero == null ? shown : Hero(tag: widget.hero!, child: shown);
  }
}

/// A picture decoded tiny and stretched over its box, which blurs it without a blur filter to draw on every frame
class BlurredPicture extends StatelessWidget {
  final String url;

  const BlurredPicture({super.key, required this.url});

  @override
  Widget build(BuildContext context) => Image(
        image: ResizeImage(CachedNetworkImageProvider(url), width: 12, height: 12),
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
}
