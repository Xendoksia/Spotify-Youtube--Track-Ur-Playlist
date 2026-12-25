package com.songlog.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Asks the app's catalog check (inCatalog in Dart, entry point backgroundCheck) whether a video app's song is a song,
 * in a Flutter engine without a screen, so the home screen widgets show and count it only then, the app open or not.
 * One song at a time, each asked once while the process lives unless no answer came (offline). The engine opens no
 * account session, so it never meets the one the app's screen or PlaySender keeps.
 */
object SongCheck {
    // An answer that does not come gives up well before Android would stop the process's work
    private const val GIVE_UP_MS = 60_000L

    private val main = Handler(Looper.getMainLooper())
    private val queue = ArrayDeque<Pair<String, String>>()
    private val asked = mutableSetOf<String>()
    private var engine: FlutterEngine? = null
    private var waiting: String? = null
    private var app: Context? = null
    private val giveUp = Runnable {
        done(answered = false)
        app?.let(::next)
    }

    fun ask(context: Context, artist: String, title: String) {
        val appContext = context.applicationContext
        main.post {
            app = appContext
            if (!asked.add(PlayRecorder.key(artist, title))) return@post
            queue.addLast(artist to title)
            if (engine == null) next(appContext)
        }
    }

    private fun next(context: Context) {
        val (artist, title) = queue.removeFirstOrNull() ?: return
        val key = PlayRecorder.key(artist, title)
        waiting = key
        val engine = try {
            FlutterEngine(context)
        } catch (_: Exception) {
            asked.remove(key)
            return
        }
        this.engine = engine
        MethodChannel(engine.dartExecutor.binaryMessenger, "playlist_tracker/check").setMethodCallHandler { call, result ->
            result.success(null)
            val song = (call.arguments as? Map<*, *>)?.get("song") as? Boolean
            if (song != null) SonglogWidget.verdict(context, artist, title, song)
            done(answered = song != null)
            next(context)
        }
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context)
        loader.ensureInitializationComplete(context, null)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "backgroundCheck"), listOf(artist, title)
        )
        main.postDelayed(giveUp, GIVE_UP_MS)
    }

    private fun done(answered: Boolean) {
        main.removeCallbacks(giveUp)
        // Without an answer the song is asked again the next time it shows
        if (!answered) waiting?.let { asked.remove(it) }
        waiting = null
        engine?.destroy()
        engine = null
    }
}
