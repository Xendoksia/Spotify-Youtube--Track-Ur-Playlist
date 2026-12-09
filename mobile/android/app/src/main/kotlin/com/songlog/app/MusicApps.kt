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
    /** The package of each app, by the id plays keep */
    val packages = mapOf(
        "com.spotify.music" to "spotify",
        "com.google.android.apps.youtube.music" to "ytmusic",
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

    private val topic = Regex("\\s+-\\s+Topic$", RegexOption.IGNORE_CASE)
    private val note = Regex(
        "\\s*[(\\[](official\\s+(music\\s+)?(video|audio|visualizer|lyric\\s+video)|lyrics?(\\s+video)?|" +
            "audio|video|visualizer|hd|4k)[)\\]]\\s*$",
        RegexOption.IGNORE_CASE
    )

    /**
     * The artist and title as the plays keep them: "Artist - Topic" channels and "(Official Video)" notes of video
     * apps left out, as the desktop app's apps.clean. Spotify's names are kept as they are, so its plays keep their
     * keys.
     */
    fun clean(app: String?, artist: String, title: String): Pair<String, String> {
        if (app == null || app == "spotify") return artist to title
        var name = title
        while (true) {
            val shorter = note.replace(name, "")
            if (shorter == name) break
            name = shorter
        }
        return topic.replace(artist, "").trim() to name.trim()
    }

    /** The artist and title of a session's song, cleaned, or null without them */
    fun song(controller: MediaController?): Pair<String, String>? {
        val metadata = controller?.metadata ?: return null
        val title = metadata.getString(MediaMetadata.METADATA_KEY_TITLE)
        val artist = metadata.getString(MediaMetadata.METADATA_KEY_ARTIST)
        if (title.isNullOrBlank() || artist.isNullOrBlank()) return null
        return clean(idOf(controller), artist, title)
    }
}
