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

    // The same rules as the desktop app's music/apps.py: words that mark a video's note rather than the song
    private const val NOISE = "official|video|audio|lyrics?|visuali[sz]er|mash-?up|hd|hq|4k|8k|1080p|720p|" +
        "m\\s*/?\\s*v|clip|klip|sözleri|sözler|letra|legendado|altyaz\\w*|subtitles?|subs?|cc|full\\s+song|music"
    private val options = setOf(RegexOption.IGNORE_CASE)
    private val topic = Regex("\\s+-\\s+Topic$", options)
    private val vevo = Regex("(?<=\\w)VEVO$|\\s+(official|vevo)$", options)
    private val brackets = Regex("\\s*[(\\[【「]([^()\\[\\]【】「」]*)[)\\]】」]", options)
    private val noisy = Regex("\\b($NOISE)\\b", options)
    private val dashTail = Regex("\\s+[-–—~]\\s+((?:$NOISE)(?:\\s+(?:$NOISE))*)\\s*$", options)
    private val wordTail = Regex("\\s+(lyrics?|mash-?up|official\\s+video|music\\s+video)\\s*$", options)
    private val pipe = Regex("\\s*[|｜]\\s*.*$")
    private val stitched = Regex("\\b(mash-?ups?|medley|megamix|vs\\.?)(?!\\w)|\\s[x×]\\s", options)

    /** Whether a video app plays a mashup, medley or megamix, which is not one song and is not recorded, as the
     * desktop app's apps.skipped. Spotify's tracks are real releases and always count. */
    fun skipped(app: String?, title: String): Boolean = app != null && app != "spotify" && stitched.containsMatchIn(title)

    /**
     * The artist and title as the plays keep them, as the desktop app's apps.clean. A video app plays any video as a
     * song, so its names lose what only the video carries: "Artist - Topic", "ArtistVEVO" and "Artist Official"
     * channels, everything after a "|", the artist written again at the start ("Thousand Foot Krutch: Fly On The
     * Wall") or end, notes in brackets such as "(Official Video)", "[Lyrics]", "(Mashup)" or "(Şarkı Sözleri)", and such
     * words after a dash or at the end.
     * Spotify's names are kept as they are, so its plays keep their keys.
     */
    fun clean(app: String?, artist: String, title: String): Pair<String, String> {
        if (app == null || app == "spotify") return artist to title
        var singer = vevo.replace(topic.replace(artist.trim(), ""), "").trim().ifEmpty { artist.trim() }
        var name = pipe.replace(title, "").trim().ifEmpty { title.trim() }
        for (separator in listOf(" - ", " – ", " — ", ": ")) {
            val at = name.indexOf(separator)
            // Compared without spaces, so "LinkinParkVEVO" finds "Linkin Park - Numb", whose artist is the better one
            val head = name.substring(0, maxOf(at, 0)).trim()
            if (at > 0 && head.replace(" ", "").equals(singer.replace(" ", ""), ignoreCase = true) &&
                at + separator.length < name.length) {
                singer = head
                name = name.substring(at + separator.length).trim()
                break
            }
        }
        for (separator in listOf(" - ", " – ", " — ")) {
            val at = name.lastIndexOf(separator)
            // The artist written at the end instead, as YouTube's "Numb (Official Music Video) – Linkin Park"
            val tail = name.substring(maxOf(at, 0) + separator.length)
            if (at > 0 && tail.replace(" ", "").equals(singer.replace(" ", ""), ignoreCase = true)) {
                name = name.substring(0, at).trim()
                break
            }
        }
        while (true) {
            var shorter = brackets.replace(name) { if (noisy.containsMatchIn(it.groupValues[1])) "" else it.value }
            shorter = wordTail.replace(dashTail.replace(shorter, ""), "").trim()
            if (shorter == name || shorter.isEmpty()) break
            name = shorter
        }
        return singer to name.split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ").ifEmpty { title.trim() }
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
