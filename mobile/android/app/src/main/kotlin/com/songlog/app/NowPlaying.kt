package com.songlog.app

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * What the music apps play on the phone (MusicApps), read from their media sessions (the ones their notifications
 * show), sent to Flutter as it changes: the app playing now, else the one followed so far. Needs notification access
 * for MediaListener.
 */
class NowPlaying(private val context: Context, messenger: BinaryMessenger) : EventChannel.StreamHandler {
    companion object {
        const val SPOTIFY = "com.spotify.music"
        private const val POLL_MS = 2_000L
    }

    private val store = PlayStore(context)
    private val listener = ComponentName(context, MediaListener::class.java)
    private val sessions = context.getSystemService(MediaSessionManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private var events: EventChannel.EventSink? = null
    private var controller: MediaController? = null
    private var watched: List<MediaController> = emptyList()
    private var listening = false

    private val sessionsChanged = MediaSessionManager.OnActiveSessionsChangedListener { follow(it) }

    private val callback = object : MediaController.Callback() {
        override fun onMetadataChanged(metadata: MediaMetadata?) = pick()
        override fun onPlaybackStateChanged(state: PlaybackState?) = pick()
        override fun onSessionDestroyed() = refresh()
    }

    init {
        MethodChannel(messenger, "playlist_tracker/now_playing").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasAccess" -> result.success(hasAccess())
                "openSettings" -> {
                    context.startActivity(
                        Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    )
                    result.success(null)
                }
                // After coming back from the settings, where access may have just been given
                "restart" -> {
                    ListenerKeeper.revive(context)
                    stop()
                    if (events != null) start()
                    result.success(null)
                }
                // The plays recorded here and not sent yet, and this phone's name for the Account page
                "unsyncedPlays" -> result.success(store.unsynced())
                "markSynced" -> {
                    @Suppress("UNCHECKED_CAST")
                    for (play in call.arguments as List<Map<String, Any>>) {
                        store.markSynced(play["uid"] as String, (play["ms_played"] as Number).toLong())
                    }
                    result.success(null)
                }
                "deviceName" -> result.success(
                    if (Build.MODEL.startsWith(Build.MANUFACTURER, ignoreCase = true)) Build.MODEL
                    else "${Build.MANUFACTURER.replaceFirstChar { it.uppercase() }} ${Build.MODEL}"
                )
                // The Recording settings page: the phone's maker, whether battery saving leaves the app alone, and
                // the pages where that and the maker's own app launch rules are set
                "maker" -> result.success(Build.MANUFACTURER.lowercase())
                // What the home screen widgets show, from the app's fresh data (SonglogWidget.fromApp)
                "updateWidget" -> {
                    (call.arguments as? Map<*, *>)?.let { SonglogWidget.fromApp(context, it) }
                    result.success(null)
                }
                // The catalog's answer for a video app's song, found as the app sends the plays
                "widgetVerdict" -> {
                    (call.arguments as? Map<*, *>)?.let { values ->
                        val song = values["song"] as? Boolean
                        if (song != null) SonglogWidget.verdict(context, "${values["artist"]}", "${values["name"]}", song)
                    }
                    result.success(null)
                }
                // Covers turned off from afar, as the app read them (data/cover_policy.dart)
                "coverPolicy" -> {
                    (call.arguments as? Map<*, *>)?.let { values ->
                        val covers = values["covers"] as? Boolean ?: true
                        val blocked = (values["blocked"] as? List<*>)?.map { "$it" } ?: emptyList()
                        if (CoverRule.set(context, covers, blocked)) SonglogWidget.coversChanged(context)
                    }
                    result.success(null)
                }
                // The widgets placed and their sizes, for the app to draw the layout's chrome at (WidgetLook)
                "widgetSizes" -> result.success(SonglogWidget.sizes(context))
                "batteryOk" -> result.success(
                    (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
                        .isIgnoringBatteryOptimizations(context.packageName)
                )
                "openBattery" -> {
                    open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    result.success(null)
                }
                "openAppLaunch" -> {
                    // Honor's and Huawei's app launch page where they have one, else the app's own settings page
                    val pages = listOf(
                        ComponentName("com.hihonor.systemmanager", "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
                        ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
                    )
                    val opened = pages.any { page -> open(Intent().setComponent(page)) }
                    if (!opened) {
                        open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:${context.packageName}")))
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, "playlist_tracker/now_playing/events").setStreamHandler(this)
        // Recording goes on from here if Android stopped it since the app was last open
        ListenerKeeper.revive(context)
        if (hasAccess()) ListenerKeeper.schedule(context)
    }

    private fun hasAccess() = ListenerKeeper.hasAccess(context)

    /** Opens a settings page; false when the phone has no such page */
    private fun open(intent: Intent): Boolean = try {
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: Exception) {
        false
    }

    /** Read again every 2 seconds while the app listens: Honor holds back the sessions' events while the app is in the
     * background, so the last one told can be stale (a song paused at its start while it plays on) */
    private val poll = object : Runnable {
        override fun run() {
            if (events == null) return
            refresh()
            PlayRecorder.poke()
            main.postDelayed(this, POLL_MS)
        }
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
        events = sink
        PlayRecorder.onRecorded = { main.post { send() } }
        start()
        main.removeCallbacks(poll)
        main.postDelayed(poll, POLL_MS)
    }

    override fun onCancel(arguments: Any?) {
        main.removeCallbacks(poll)
        stop()
        PlayRecorder.onRecorded = null
        events = null
    }

    private fun start() {
        if (listening || !hasAccess()) {
            send()
            return
        }
        try {
            sessions.addOnActiveSessionsChangedListener(sessionsChanged, listener, main)
            listening = true
            follow(sessions.getActiveSessions(listener))
        } catch (_: SecurityException) {
            // Access was taken back between the check and here
            send()
        }
    }

    private fun stop() {
        if (listening) sessions.removeOnActiveSessionsChangedListener(sessionsChanged)
        listening = false
        watched.forEach { it.unregisterCallback(callback) }
        watched = emptyList()
        controller = null
    }

    /** Watch the sessions of the apps recorded among the active ones */
    private fun follow(active: List<MediaController>?) {
        val allowed = MusicApps.known(active)
        watched.filter { old -> allowed.none { it.sessionToken == old.sessionToken } }
            .forEach { it.unregisterCallback(callback) }
        allowed.filter { new -> watched.none { it.sessionToken == new.sessionToken } }
            .forEach { it.registerCallback(callback, main) }
        watched = allowed
        pick()
    }

    private fun pick() {
        controller = MusicApps.choose(context, watched, controller)
        send()
    }

    private fun refresh() {
        try {
            follow(if (listening) sessions.getActiveSessions(listener) else null)
        } catch (_: SecurityException) {
            follow(null)
        }
    }

    private fun send() {
        events?.success(snapshot())
    }

    /** The song and where it is, or null when Spotify plays nothing (or there is no access) */
    private fun snapshot(): Map<String, Any?>? {
        val playing = controller ?: return null
        val metadata = playing.metadata ?: return null
        val state = playing.playbackState
        val (artist, title) = MusicApps.clean(
            MusicApps.idOf(playing),
            metadata.getString(MediaMetadata.METADATA_KEY_ARTIST) ?: "",
            metadata.getString(MediaMetadata.METADATA_KEY_TITLE) ?: return null,
        )
        val position = state?.position?.takeIf { it >= 0 && state.state != PlaybackState.STATE_NONE }
        // The position was read at lastPositionUpdateTime (time since boot); as wall clock time for Dart
        val positionAt = state?.lastPositionUpdateTime?.let {
            System.currentTimeMillis() - (SystemClock.elapsedRealtime() - it)
        }
        return mapOf(
            "app" to playing.packageName,
            "title" to title,
            "artist" to artist,
            "album" to (metadata.getString(MediaMetadata.METADATA_KEY_ALBUM) ?: ""),
            "duration" to metadata.getLong(MediaMetadata.METADATA_KEY_DURATION).takeIf { it > 0 },
            "position" to position,
            "positionAt" to positionAt,
            "speed" to (state?.playbackSpeed?.toDouble() ?: 1.0),
            "playing" to (state?.state == PlaybackState.STATE_PLAYING),
            // Stored as a play of the phone (30 seconds listened)
            "recorded" to (PlayRecorder.recordedKey == PlayRecorder.key(artist, title)),
        )
    }
}
