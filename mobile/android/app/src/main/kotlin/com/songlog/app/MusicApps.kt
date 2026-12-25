package com.songlog.app

import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.PlaybackState
import org.json.JSONArray

/**
 * The music apps whose songs are recorded, as the desktop app's music/apps.py: each app's package and the id a play
 * keeps of it ("spotify", "ytmusic" ...). The user turns apps off on the Account page's recording card, which Flutter
 * keeps as RECORD_APPS (the ids of those on); without it every app here is recorded.
 */
object MusicApps {
    /** The package of each app, by the id plays keep. A song played in YouTube counts as YouTube Music's, as the
     * desktop app counts one played on YouTube in a browser, and Deezer's catalog check leaves out the videos that are
     * not songs */
    val packages = mapOf(
        "com.spotify.music" to "spotify",
        "com.google.android.apps.youtube.music" to "ytmusic",
        "com.google.android.youtube" to "ytmusic",
        "com.apple.android.music" to "apple",
        "deezer.android.app" to "deezer",
        "com.soundcloud.android" to "soundcloud",
        "com.amazon.mp3" to "amazon",
        "com.aspiro.tidal" to "tidal",
        "com.turkcell.gncplay" to "fizy",
    )

    fun idOf(controller: MediaController?): String? = controller?.let { packages[it.packageName] }

    /** Whether an app plays videos (YouTube and YouTube Music), whose plays count only when the catalog knows them as
     * songs */
    fun video(id: String?) = id == "ytmusic"

    /** The ids of the apps recorded, all of them unless the user turned some off */
    fun recorded(context: Context): Set<String> {
        val saved = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.RECORD_APPS", null) ?: return packages.values.toSet()
        return try {
            val list = JSONArray(saved)
            (0 until list.length()).map { list.getString(it) }.toSet()
        } catch (_: Exception) {
            packages.values.toSet()
        }
    }

    /** The sessions of the known music apps, recorded or not, so turning one on or off counts at once */
    fun known(active: List<MediaController>?): List<MediaController> = active.orEmpty().filter { idOf(it) != null }

    /** The session to follow among the apps recorded now: the one playing, else the one followed so far, else the
     * first */
    fun choose(context: Context, known: List<MediaController>, current: MediaController?): MediaController? {
        val on = recorded(context)
        val sessions = known.filter { idOf(it) in on }
        return sessions.firstOrNull { it.playbackState?.state == PlaybackState.STATE_PLAYING }
            ?: sessions.firstOrNull { it.sessionToken == current?.sessionToken }
            ?: sessions.firstOrNull()
    }

    // The same rules as the desktop app's music/apps.py. A letter, a digit or "_" in any script
    private const val W = "[\\p{L}\\p{N}_]"

    // Words that make a video another take on the song it names (apps.VERSION, data/catalog.dart): a note cleaned
    // away keeps them, so "(Official Remix Video)" is "(Remix)" and the catalog check still sees the remix
    private const val VERSION_WORDS = "remix|rmx|bootleg|flip|rework|vip|remake|reprise|nightcore|daycore|" +
        "sped[\\s-]?up|speed[\\s-]?up|h[ıiİI]zland[ıiİI]r[ıiİI]lm[ıiİI][şŞsS]|slowed|" +
        "yava[şŞsS]lat[ıiİI]lm[ıiİI][şŞsS]|reverb(?:ed)?|8d|bass[\\s-]?boost(?:ed)?|instrumental|" +
        "enstr[üÜuU]mantal|a[\\s-]?cappella|acapp?ella|vocals?[\\s-]only|backing[\\s-]track|karaoke|live|" +
        "canl[ıiİI]|en[\\s-]vivo|ao[\\s-]vivo|acoustic|akustik|ac[úÚuU]stic[oa]|unplugged|sessions?|rehearsal|" +
        "soundcheck|demo|outtake|extended|epic|orchestral|symphonic|piano|music[\\s-]?box|8[\\s-]?bit|lo[\\s-]?fi|" +
        "phonk|hardstyle|jersey[\\s-]club|audio[\\s-]edit|teaser|trailer|snippet|loop(?:ed)?|full[\\s-]album|" +
        "[aáÁ]lbum[\\s-]completo|concert|cover|reaction|reacts|reacting|tutorial|parody|shorts|" +
        "\\d+[\\s-]?(?:hours?|hrs?|saat)"
    private const val VERSION_KIND = "(?!(?:album|single|radio|original|explicit|clean|official|full|tv|short|main|" +
        "lp|ep|mono|stereo|remaster(?:ed)?|new|\\d+)(?!$W))$W+(?:['’]s)?"
    private val options = setOf(RegexOption.IGNORE_CASE)
    private val version = Regex(
        "(?<!$W)(?:(?:$VERSION_WORDS)|$VERSION_KIND\\s+(?:version|ver\\.?|versi[oóÓ]n|versiyon(?:u)?|mix))(?!$W)",
        options,
    )

    // Words that mark a video's note rather than the song: "(Official Video)", "[Lyrics]", "(Şarkı Sözleri)",
    // "(Tradução)"
    private const val NOISE = "official|video|audio|lyrics?|visuali[sz]er|mash-?up|hd|hq|4k|8k|1080p|720p|" +
        "m\\s*/?\\s*v|clip|klip|s[öÖ]zleri|s[öÖ]zler|letra|legendad[oa]|altyaz$W*|subtitles?|subtitulad[oa]s?|" +
        "subs?|cc|tradu$W*|paroles|[çÇcC]eviri|歌詞|가사|full\\s+song|music"
    private val topic = Regex("\\s+-\\s+Topic$", options)
    private val vevo = Regex("(?<=\\w)VEVO$|\\s+(official|vevo)$", options)
    private val brackets = Regex("\\s*[(\\[【「『（［]([^()\\[\\]【】「」『』（）［］]*)[)\\]】」』）］]", options)
    private val noisy = Regex("(?<!$W)($NOISE)(?!$W)", options)
    // Such words after a dash, " - Official Video" or " -MUSiC CLiP-", or ending the title, " Lyrics", "」Official MV"
    private val dashTail = Regex("\\s+[-–—~]\\s*((?:$NOISE)(?:\\s+(?:$NOISE))*)\\s*[-–—~]?\\s*$", options)
    private val wordTail = Regex(
        "(?:\\s+|(?<=[」』】）)\\]]))(?:with\\s+)?(lyrics?(?:\\s+video)?|mash-?up|" +
            "official\\s+(?:music\\s+)?(?:video|audio|m\\s*/?\\s*v)|music\\s+video|m\\s*/?\\s*v)\\s*$",
        options,
    )
    private val pipe = Regex("\\s*[|｜]\\s*.*$")
    // Hashtags such as "#LinkinPark" say nothing of the song, but "#shorts" marks a clip of it
    private val hashtag = Regex("(?<!\\S)#$W+")
    private val shorts = Regex("(?<!\\S)#shorts?(?!$W)", options)
    // Emoji and other marks standing alone between words: "Numb 🔥 (Lyrics)"
    private val marks = Regex("[\\p{So}\\p{Sk}\\p{Cf}\\p{Mn}\\p{Me}\\p{Cs}]+")
    private val spaces = Regex("\\s+")
    // A title quoted after its artist, as Korean and Japanese channels write it: "'How You Like That' M/V",
    // "YOASOBI「夜に駆ける」"
    private val quoted = Regex("^[\"'“‘](.+)[\"'”’]$")
    private val artistQuoted = Regex("^(.+?)\\s*[「『](.+)[」』]$")
    // Not a song but songs stitched together, also two songs or bands joined with "x" or "vs", which in a video app is
    // a mashup far more often than a real duet
    private val stitched = Regex("(?<!$W)(mash[\\s-]?ups?|medley|megamix|vs\\.?)(?!$W)|\\s[x×]\\s", options)

    /** The take words of a note cleaned away, as written: "Remix" of "(Official Remix Video)" */
    private fun kept(text: String): String = version.findAll(text).joinToString(" ") { it.value }

    /** Two names compared without spaces or case: "LinkinParkVEVO" is "Linkin Park" */
    private fun same(a: String, b: String): Boolean =
        a.replace(spaces, "").equals(b.replace(spaces, ""), ignoreCase = true)

    /** Whether a video app plays a mashup, medley or megamix, which is not one song and is not recorded, as the
     * desktop app's apps.skipped. Spotify's tracks are real releases and always count. */
    fun skipped(app: String?, title: String): Boolean = app != null && app != "spotify" && stitched.containsMatchIn(title)

    /**
     * The artist and title as the plays keep them, as the desktop app's apps.clean. A video app plays any video as a
     * song, so its names lose what only the video carries: "Artist - Topic", "ArtistVEVO" and "Artist Official"
     * channels, everything after a "|", hashtags, emoji, the artist written again at the start ("Thousand Foot Krutch:
     * Fly On The Wall") or end, notes in brackets such as "(Official Video)", "[Lyrics]", "(Mashup)" or "(Şarkı
     * Sözleri)", and such words after a dash or at the end. A take named in what goes stays in brackets, so the
     * catalog check sees it: "Numb | Slowed + Reverb" is "Numb (Slowed Reverb)", "Numb #shorts" is "Numb (Shorts)".
     * Spotify's names are kept as they are, so its plays keep their keys.
     */
    fun clean(app: String?, artist: String, title: String): Pair<String, String> {
        if (app == null || app == "spotify") return artist to title
        var singer = vevo.replace(topic.replace(artist.trim(), ""), "").trim().ifEmpty { artist.trim() }
        val takes = listOfNotNull(pipe.find(title)?.let { kept(it.value) }, "Shorts".takeIf { shorts.containsMatchIn(title) })
        var name = pipe.replace(title, "").trim().ifEmpty { title.trim() }
        name = hashtag.replace(name, "").trim().ifEmpty { name }
        for (separator in listOf(" - ", " – ", " — ", ": ")) {
            val at = name.indexOf(separator)
            // Compared without spaces, so "LinkinParkVEVO" finds "Linkin Park - Numb", whose artist is the better one
            if (at <= 0) continue
            val head = name.substring(0, at).trim()
            if (same(head, singer) && at + separator.length < name.length) {
                singer = head
                name = name.substring(at + separator.length).trim()
                break
            }
        }
        for (separator in listOf(" - ", " – ", " — ")) {
            val at = name.lastIndexOf(separator)
            // The artist written at the end instead, as YouTube's "Numb (Official Music Video) – Linkin Park". Not
            // looked for in a title shorter than the dash, such as an empty one, which would end before it
            if (at <= 0) continue
            val tail = name.substring(at + separator.length)
            if (same(tail, singer)) {
                name = name.substring(0, at).trim()
                break
            }
        }
        while (true) {
            // A note that is the video's goes, one mixing both keeps its take, one that is the song's stays whole
            var shorter = brackets.replace(name) {
                if (!noisy.containsMatchIn(it.groupValues[1])) it.value
                else kept(it.groupValues[1]).let { take -> if (take.isEmpty()) "" else " ($take)" }
            }
            shorter = wordTail.replace(dashTail.replace(shorter, ""), "").trim()
            if (shorter == name || shorter.isEmpty()) break
            name = shorter
        }
        artistQuoted.find(name)?.let { if (same(it.groupValues[1], singer)) name = it.groupValues[2].trim() }
        name = quoted.find(name)?.groupValues?.get(1)?.trim()?.ifEmpty { null } ?: name
        val words = name.split(spaces).filter { it.isNotEmpty() && !marks.matches(it) }
        val take = takes.filter { it.isNotEmpty() }.joinToString(" ")
        return singer to (if (take.isEmpty()) words else words + "($take)").joinToString(" ").ifEmpty { title.trim() }
    }

    /** The artist and title of a session's song, cleaned, or null without them */
    fun song(controller: MediaController?): Pair<String, String>? {
        val metadata = controller?.metadata ?: return null
        val title = metadata.getString(MediaMetadata.METADATA_KEY_TITLE)
        val artist = metadata.getString(MediaMetadata.METADATA_KEY_ARTIST)
        if (title.isNullOrBlank() || artist.isNullOrBlank()) return null
        // A mashup or medley is no song: the recorder sees nothing to record
        if (skipped(idOf(controller), title)) return null
        return clean(idOf(controller), artist, title)
    }
}
