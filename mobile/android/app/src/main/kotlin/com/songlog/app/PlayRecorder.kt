package com.songlog.app

import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSession
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID

/**
 * Records what the music apps play on the phone (MusicApps: Spotify, YouTube Music and others the user did not turn
 * off), by the desktop app's rules (music/nowplaying.py): a song counts as
 * played once it has been listened to for 30 seconds, and the time actually listened is stored. Runs in
 * MediaListener, so it goes on while the app is closed; the app, or PlaySender while it is closed, sends the plays
 * to Supabase (PlayStore).
 *
 * The time listened is how far the song moved on while playing, so the hours Android keeps the app asleep are
 * counted once it wakes, and seeking forward counts only as the time that passed.
 */
class PlayRecorder(private val context: Context, private val listener: ComponentName) {
    companion object {
        const val MIN_PLAY_MS = 30_000L
        // A tick while playing, so a play is stored at 30 seconds and its time saved now and then
        const val TICK_MS = 5_000L
        const val SAVE_EVERY_MS = 30_000L
        // Without a position the time between two ticks counts, at most this much (the phone slept)
        const val MAX_TICK_MS = 15_000L
        // A song seen again this soon after its play ended, past its start, is the same play going on
        const val RESUME_MS = 60_000L
        // Before this position a song seen again, or jumping back, counts as started over
        const val RESTART_POSITION_MS = 15_000L

        /** The key of the play stored last while it still plays, for the mini player's "recorded" mark */
        @Volatile
        var recordedKey: String? = null

        /** The recorder running in MediaListener, asked to look at the sessions again (poke) */
        @Volatile
        var running: PlayRecorder? = null

        /** Look at the active sessions again: Honor holds back session events in the background and a new session
         * (YouTube Music opens one per song) can go unnoticed. Called by the mini player while the app is open and by
         * ListenerKeeper's job */
        fun poke() {
            running?.let { recorder -> recorder.main.post { recorder.refresh() } }
        }

        /** Told when a play is stored (NowPlaying sends the mini player the change) */
        @Volatile
        var onRecorded: (() -> Unit)? = null

        fun textKey(text: String) = text.lowercase().split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ")

        fun key(artist: String, title: String) = textKey(artist) + "|" + textKey(title)

        fun utc(millis: Long): String =
            SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }
                .format(Date(millis))
    }

    private class Play(
        val key: String, val artist: String, val name: String, var album: String, val playedAt: String,
        var ms: Long = 0, var savedMs: Long = 0, var uid: String? = null, var position: Long? = null,
        val app: String? = null,
        /** The listening time the home screen widgets have counted of it */
        var widgetMs: Long = 0,
    )

    private val store = PlayStore(context)
    private val sessions = context.getSystemService(MediaSessionManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private var controller: MediaController? = null

    /** The sessions of the apps recorded, each told about its changes; the one playing is followed */
    private var watched: List<MediaController> = emptyList()
    /** The sessions just found and not yet read: their song may have played for a while before it was seen */
    private val unseen = mutableSetOf<MediaSession.Token>()
    private var play: Play? = null
    private var ended: Pair<Play, Long>? = null
    // The song and its playing the widgets were last told about, so they are drawn on a change only
    private var widgetKey: String? = null
    private var widgetPlaying = false
    // Whether the widgets were given the song's picture: a music app often sends it a moment after the song's name
    private var widgetArt = false
    private var lastTick = SystemClock.elapsedRealtime()

    private val sessionsChanged = MediaSessionManager.OnActiveSessionsChangedListener { follow(it) }
    private val callback = object : MediaController.Callback() {
        override fun onMetadataChanged(metadata: MediaMetadata?) = pick()
        override fun onPlaybackStateChanged(state: PlaybackState?) = pick()
        override fun onSessionDestroyed() = refresh()
    }
    private val ticker = Runnable { tick() }

    fun start() {
        running = this
        try {
            sessions.addOnActiveSessionsChangedListener(sessionsChanged, listener, main)
            follow(sessions.getActiveSessions(listener))
        } catch (_: SecurityException) {
            // No notification access (taken back): nothing can be read
        }
    }

    fun stop() {
        if (running === this) running = null
        tick()
        finish()
        sessions.removeOnActiveSessionsChangedListener(sessionsChanged)
        watched.forEach { it.unregisterCallback(callback) }
        watched = emptyList()
        controller = null
        main.removeCallbacks(ticker)
    }

    private fun follow(active: List<MediaController>?) {
        val allowed = MusicApps.known(active)
        watched.filter { old -> allowed.none { it.sessionToken == old.sessionToken } }
            .forEach { it.unregisterCallback(callback) }
        allowed.filter { new -> watched.none { it.sessionToken == new.sessionToken } }
            .forEach {
                it.registerCallback(callback, main)
                unseen.add(it.sessionToken)
            }
        unseen.retainAll(allowed.map { it.sessionToken }.toSet())
        watched = allowed
        pick()
    }

    /** Follow the app playing now: another app starting ends the play of the one before */
    private fun pick() {
        val chosen = MusicApps.choose(context, watched, controller)
        // Another app takes over: the play of the one before is first settled at its last position, so a song past
        // 30 seconds is recorded even when the phone held back the ticks while it played (Honor does)
        if (controller != null && chosen?.sessionToken != controller?.sessionToken) tick()
        controller = chosen
        tick()
    }

    private fun refresh() {
        try {
            follow(sessions.getActiveSessions(listener))
        } catch (_: SecurityException) {
            follow(null)
        }
    }

    private fun tick() {
        main.removeCallbacks(ticker)
        val now = SystemClock.elapsedRealtime()
        val elapsed = now - lastTick
        lastTick = now
        val player = controller
        val metadata = player?.metadata
        val state = player?.playbackState
        val song = MusicApps.song(player)
        // Spotify Connect and casting: the phone controls a song playing on another device, which records it itself
        val remote = player?.playbackInfo?.playbackType == MediaController.PlaybackInfo.PLAYBACK_TYPE_REMOTE
        if (player == null || metadata == null || song == null || remote) {
            if (player == null || remote) {
                finish()
                if (widgetPlaying) {
                    widgetPlaying = false
                    SonglogWidget.stopped(context)
                }
            }
            return
        }
        val (artist, title) = song
        val app = MusicApps.idOf(player)
        val playing = state?.state == PlaybackState.STATE_PLAYING
        // YouTube says stopped or buffering at 0 for a moment between an ad and the video: not where the song is
        val position = state?.takeIf {
            it.state != PlaybackState.STATE_NONE && it.position >= 0 && (playing || it.position > 0)
        }?.let {
            if (playing) it.position + ((now - it.lastPositionUpdateTime) * it.playbackSpeed).toLong() else it.position
        }
        val key = key(artist, title)
        val firstLook = unseen.remove(player.sessionToken)
        // How long ago a paused song stopped
        val sincePause = if (!playing && state != null) now - state.lastPositionUpdateTime else 0L
        var current = play
        val previous = current?.position
        val restarted = current != null && current.key == key && current.ms >= MIN_PLAY_MS && playing &&
            position != null && previous != null && position + 5_000 < previous && position < RESTART_POSITION_MS
        if (current != null && (current.key != key || restarted)) {
            finish()
            if (restarted) ended = null
            current = null
        }
        val album = metadata.getString(MediaMetadata.METADATA_KEY_ALBUM) ?: ""
        if (current == null) {
            val played = position?.takeIf { it < 15 * 60_000 }
            // A paused song began before it stopped, so the play stored before an update is still found by its start
            val started = System.currentTimeMillis() - sincePause - (played ?: 0)
            current = resumed(key, position, now) ?: stored(artist, title, started) ?: Play(
                key, artist, title, album, utc(started), app = app,
                // Started while the recorder was not looking (Honor holds back events and ticks, and a session opened
                // while Songlog was in the background, as YouTube's, is found only later): what it played until now
                // counts while it plays. A session found paused gets nothing, as a music app opening puts back its
                // last song paused where it stopped, which looks just paused (Apple Music's Fly On the Wall at 89
                // seconds was recorded without playing), and a song seen jumping ahead in a session already watched
                // (a seek or a resume) gets nothing
                ms = when {
                    played == null -> 0
                    playing && (firstLook || played <= elapsed + 2_000) -> played
                    else -> 0
                },
            )
            play = current
        } else if (playing && position != null && previous != null && current.uid == null &&
            position + 5_000 < previous && position < RESTART_POSITION_MS) {
            // Started over before it was stored: YouTube plays an ad under the video's name first, then the video from
            // its start, so only the time since counts
            current.ms = position
        } else if (position != null && previous != null) {
            // Also when it has just paused: the song moved on until then
            current.ms += (position - previous).coerceIn(0, elapsed + 1_000)
        } else if (playing) {
            current.ms += elapsed.coerceAtMost(MAX_TICK_MS)
        }
        if (position != null) current.position = position
        if (current.album.isEmpty()) current.album = album
        val art = metadata.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART) != null ||
            metadata.getBitmap(MediaMetadata.METADATA_KEY_ART) != null
        if (key != widgetKey || playing != widgetPlaying || (art && !widgetArt)) {
            widgetKey = key
            widgetPlaying = playing
            widgetArt = art
            SonglogWidget.nowPlaying(context, artist, title, playing, metadata, MusicApps.video(app))
        }

        if (current.ms >= MIN_PLAY_MS && current.uid == null) {
            current.uid = UUID.randomUUID().toString()
            store.add(
                current.uid!!, current.playedAt, current.artist, current.name, current.album, current.ms,
                current.app ?: app,
            )
            PlaySender.schedule(context)
            current.savedMs = current.ms
            recordedKey = current.key
            onRecorded?.invoke()
            current.widgetMs = current.ms
            SonglogWidget.played(context, current.ms, newPlay = true, current.artist, current.name, MusicApps.video(current.app ?: app))
            // Its cover as the app shows it, so it needs no catalog; YouTube's picture is the video's
            if (player.packageName != "com.google.android.youtube") {
                DeviceCovers.keep(context, metadata, current.artist, current.album, current.name)
            }
        } else if (current.uid != null && current.ms - current.savedMs >= SAVE_EVERY_MS) {
            save(current)
        }
        if (playing) main.postDelayed(ticker, TICK_MS)
    }

    /** The play that just ended, if this is the same song still going rather than a new play of it */
    private fun resumed(key: String, position: Long?, now: Long): Play? {
        val last = ended
        ended = null
        if (last != null && last.first.key == key && now - last.second < RESUME_MS &&
            (position == null || position >= RESTART_POSITION_MS)) {
            return last.first
        }
        return null
    }

    /**
     * The play of this song stored by the app before Android stopped it (or before an update), when the song is
     * still going: started at the same moment, by its position. Without it the rest would be a second play.
     */
    private fun stored(artist: String, title: String, started: Long): Play? {
        val (uid, playedAt, ms) = store.find(artist, title, utc(started - 15_000), utc(started + 15_000)) ?: return null
        // The album is filled in from the song's details right after
        return Play(key(artist, title), artist, title, "", playedAt, ms = ms, savedMs = ms, uid = uid).also {
            recordedKey = it.key
        }
    }

    private fun save(current: Play) {
        current.uid?.let {
            store.update(it, current.ms)
            PlaySender.schedule(context)
            // The time listened since, added to today on the widgets
            if (current.ms > current.widgetMs) {
                SonglogWidget.played(context, current.ms - current.widgetMs, newPlay = false, current.artist, current.name,
                    MusicApps.video(current.app))
                current.widgetMs = current.ms
            }
        }
        current.savedMs = current.ms
    }

    private fun finish() {
        val current = play ?: return
        save(current)
        ended = current to SystemClock.elapsedRealtime()
        play = null
        if (recordedKey == current.key) recordedKey = null
    }
}

/** The plays recorded on the phone, kept until the app has sent them to Supabase (and after, marked sent) */
class PlayStore(context: Context) :
    SQLiteOpenHelper(context.applicationContext, "phone_plays.db", null, 2) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            "CREATE TABLE plays (uid TEXT PRIMARY KEY, played_at TEXT NOT NULL, artist TEXT, name TEXT, " +
                "album TEXT, ms_played INTEGER NOT NULL, synced INTEGER NOT NULL DEFAULT 0, app TEXT)"
        )
    }

    /** Version 2: the app a play came from (MusicApps), unknown for the plays before it, which were all Spotify's */
    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) db.execSQL("ALTER TABLE plays ADD COLUMN app TEXT")
    }

    fun add(uid: String, playedAt: String, artist: String, name: String, album: String, ms: Long, app: String?) {
        writableDatabase.insert("plays", null, ContentValues().apply {
            put("app", app)
            put("uid", uid)
            put("played_at", playedAt)
            put("artist", artist)
            put("name", name)
            put("album", album)
            put("ms_played", ms)
        })
    }

    /** A play of the song started between from and to (UTC texts, compared as text): its uid, start and time */
    fun find(artist: String, name: String, from: String, to: String): Triple<String, String, Long>? =
        readableDatabase.rawQuery(
            "SELECT uid, played_at, ms_played FROM plays WHERE artist = ? AND name = ? AND played_at BETWEEN ? AND ? " +
                "ORDER BY played_at DESC LIMIT 1", arrayOf(artist, name, from, to)
        ).use { if (it.moveToFirst()) Triple(it.getString(0), it.getString(1), it.getLong(2)) else null }

    /** Whether a play started between from and to (UTC texts) */
    fun hasPlays(from: String, to: String): Boolean =
        readableDatabase.rawQuery(
            "SELECT 1 FROM plays WHERE played_at >= ? AND played_at < ? LIMIT 1", arrayOf(from, to)
        ).use { it.moveToFirst() }

    /** A longer listening time is sent again */
    fun update(uid: String, ms: Long) {
        writableDatabase.execSQL("UPDATE plays SET ms_played = ?, synced = 0 WHERE uid = ?", arrayOf<Any>(ms, uid))
    }

    fun unsynced(): List<Map<String, Any?>> =
        readableDatabase.rawQuery(
            "SELECT uid, played_at, artist, name, album, ms_played, app FROM plays WHERE synced = 0 ORDER BY played_at",
            null
        ).use { rows ->
            buildList {
                while (rows.moveToNext()) add(
                    mapOf(
                        "uid" to rows.getString(0), "played_at" to rows.getString(1), "artist" to rows.getString(2),
                        "name" to rows.getString(3), "album" to rows.getString(4), "ms_played" to rows.getLong(5),
                        "app" to (rows.getString(6) ?: "spotify"),
                    )
                )
            }
        }

    /** Sent with this listening time: a time saved since then is still to be sent */
    fun markSynced(uid: String, ms: Long) {
        writableDatabase.execSQL("UPDATE plays SET synced = 1 WHERE uid = ? AND ms_played = ?", arrayOf<Any>(uid, ms))
    }
}
