package com.songlog.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.media.MediaMetadata
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.Executors

/**
 * The home screen widgets (chosen on the canvas as W1: the app's card, in the playing song's cover color while it
 * plays). Songlog, 4 x 2: the song playing or played last, today and the streak; Today, 2 x 2: today's time and plays
 * by four hour slices. What they show is a WidgetState kept here, written whole by the app (updateWidget, both
 * devices' plays) and added to by the play recorder between, so they move without the app open.
 */
object SonglogWidget {
    private const val PREFS = "songlog_widget"
    private const val STATE = "state"
    private const val COVER_PX = 168
    private const val COVER_CORNER = 36f

    // The cover kept for the layouts' widgets, which lay it larger
    private const val COVER_RAW_PX = 320

    // Covers are scaled and widgets redrawn away from the recorder's thread, one at a time
    private val worker = Executors.newSingleThreadExecutor()

    // The cover of the song shown and that song ("artist|title"), kept in a file too, so a restarted process (Honor
    // closes it while the app is closed) still has it
    @Volatile
    private var cover: Bitmap? = null
    private var coverOf = ""
    private const val COVER_FILE = "widget_cover.jpg"
    private const val COVER_KEY = "coverKey"

    private fun songKey(state: WidgetState) = "${state.artist}|${state.title}"

    // A video app's song (YouTube, YouTube Music) is shown and counted only once the catalog says it is a song, as the
    // app sends only those: the answers kept by song, and the song playing and its time held until its answer comes
    private const val VERDICTS = "verdicts"
    private const val VERDICTS_KEPT = 400

    private class Held(val artist: String, val title: String, var playing: Boolean, var cover: Bitmap?, val at: Long)

    private var held: Held? = null
    private val heldPlays = mutableMapOf<String, Triple<Long, Boolean, Int>>()

    private fun verdicts(context: Context): JSONArray = try {
        JSONArray(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(VERDICTS, "[]"))
    } catch (_: Exception) {
        JSONArray()
    }

    /** Whether the catalog said a video app's song is a song, null before it answered */
    private fun verdictOf(context: Context, key: String): Boolean? {
        val list = verdicts(context)
        for (index in list.length() - 1 downTo 0) {
            val entry = list.optJSONArray(index) ?: continue
            if (entry.optString(0) == key) return entry.optBoolean(1)
        }
        return null
    }

    private fun keepVerdict(context: Context, key: String, song: Boolean) {
        val old = verdicts(context)
        val list = JSONArray()
        for (index in 0 until old.length()) {
            val entry = old.optJSONArray(index) ?: continue
            if (entry.optString(0) != key) list.put(entry)
        }
        list.put(JSONArray(listOf(key, song)))
        val kept = JSONArray()
        for (index in maxOf(0, list.length() - VERDICTS_KEPT) until list.length()) kept.put(list.get(index))
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(VERDICTS, kept.toString()).apply()
    }

    /**
     * The catalog's answer for a video app's song (SongCheck, or the app's own check as it sends the plays): the song
     * held is shown and its time counted when it is a song, and dropped when it is not
     */
    fun verdict(context: Context, artist: String, title: String, song: Boolean) = worker.execute {
        val key = PlayRecorder.key(artist, title)
        keepVerdict(context, key, song)
        val waiting = held?.takeIf { PlayRecorder.key(it.artist, it.title) == key }
        if (waiting != null) held = null
        val time = heldPlays.remove(key)
        if (!song || (waiting == null && time == null)) return@execute
        var state = load(context)
        if (waiting != null) state = shown(context, state, waiting.artist, waiting.title, waiting.playing, waiting.cover, waiting.at)
        if (time != null) state = state.withPlay(today(), time.first, time.second, time.third)
        save(context, state)
        draw(context, state)
    }

    /** Covers were turned off or on from afar: the kept one forgotten while they are off, the widgets drawn again */
    fun coversChanged(context: Context) = worker.execute {
        if (!CoverRule.coversOn(context)) keepCover(context, "", null)
        draw(context, load(context))
    }

    /** The cover kept for [key], or none: kept in memory and in the file */
    private fun keepCover(context: Context, key: String, picture: Bitmap?) {
        cover = picture
        coverOf = key
        val file = java.io.File(context.filesDir, COVER_FILE)
        try {
            if (picture == null) file.delete()
            else file.outputStream().use { picture.compress(Bitmap.CompressFormat.JPEG, 90, it) }
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(COVER_KEY, if (picture == null) "" else key).apply()
        } catch (_: Exception) {
        }
    }

    /** The cover of the song [state] shows, from memory or its file, none while covers are off (CoverRule) */
    private fun coverFor(context: Context, state: WidgetState): Bitmap? {
        if (!CoverRule.allowed(context, state.artist, "", state.title)) return null
        val key = songKey(state)
        if (coverOf == key) return cover
        val kept = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(COVER_KEY, "")
        if (kept != key) return null
        val picture = try {
            android.graphics.BitmapFactory.decodeFile(java.io.File(context.filesDir, COVER_FILE).path)
        } catch (_: Exception) {
            null
        }
        cover = picture
        coverOf = key
        return picture
    }

    /** A square copy of a picture at the size kept */
    private fun square(picture: Bitmap): Bitmap? = try {
        val side = minOf(picture.width, picture.height)
        Bitmap.createBitmap(picture, (picture.width - side) / 2, (picture.height - side) / 2, side, side)
            .let { Bitmap.createScaledBitmap(it, COVER_RAW_PX, COVER_RAW_PX, true) }
    } catch (_: Exception) {
        null
    }

    /** The app's cover of its last play: a file on the phone or an address, fetched here away from the recorder */
    private fun fetchCover(where: String): Bitmap? = try {
        if (where.startsWith("http")) {
            val connection = java.net.URL(where).openConnection() as java.net.HttpURLConnection
            connection.connectTimeout = 5000
            connection.readTimeout = 5000
            try {
                connection.inputStream.use { android.graphics.BitmapFactory.decodeStream(it) }
            } finally {
                connection.disconnect()
            }
        } else {
            android.graphics.BitmapFactory.decodeFile(where.removePrefix("file://"))
        }?.let(::square)
    } catch (_: Exception) {
        null
    }

    // Plain card colors, as the app's theme (lib/theme/palette.dart): ground, inner box, text, muted, green
    private data class Colors(val ground: Int, val box: Int, val text: Int, val muted: Int, val accent: Int)

    private val DARK = Colors(0xFF1F2228.toInt(), 0xFF262A31.toInt(), 0xFFE6E8EB.toInt(), 0xFF9AA1AB.toInt(),
        0xFF3FB950.toInt())
    private val LIGHT = Colors(0xFFECEFF3.toInt(), 0xFFDFE3E9.toInt(), 0xFF1F2328.toInt(), 0xFF555D6A.toInt(),
        0xFF14702F.toInt())

    fun load(context: Context): WidgetState {
        val text = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(STATE, null) ?: return WidgetState(
            language = if (Locale.getDefault().language == "tr") "tr" else "en"
        )
        return try {
            val json = JSONObject(text)
            WidgetState(
                date = json.optString("date"), plays = json.optInt("plays"), ms = json.optLong("ms"),
                slices = json.optJSONArray("slices")?.let { array -> List(WidgetState.SLICES) { array.optInt(it) } }
                    ?: List(WidgetState.SLICES) { 0 },
                streak = json.optInt("streak"), streakThrough = json.optString("streakThrough"),
                title = json.optString("title"), artist = json.optString("artist"),
                playing = json.optBoolean("playing"), at = json.optLong("at"),
                mood = if (json.has("mood")) json.optInt("mood") else null,
                yesterdayTop = json.optString("yesterdayTop"), language = json.optString("language", "en"),
                dark = json.optBoolean("dark", true), layout = json.optString("layout"),
                designs = json.optString("designs"),
            )
        } catch (_: Exception) {
            WidgetState()
        }
    }

    private fun save(context: Context, state: WidgetState) {
        val json = JSONObject().apply {
            put("date", state.date); put("plays", state.plays); put("ms", state.ms)
            put("slices", JSONArray(state.slices)); put("streak", state.streak)
            put("streakThrough", state.streakThrough); put("title", state.title); put("artist", state.artist)
            put("playing", state.playing); put("at", state.at); state.mood?.let { put("mood", it) }
            put("yesterdayTop", state.yesterdayTop); put("language", state.language); put("dark", state.dark)
            put("layout", state.layout); put("designs", state.designs)
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(STATE, json.toString()).apply()
    }

    private fun change(context: Context, how: (WidgetState) -> WidgetState) = worker.execute {
        val state = how(load(context))
        save(context, state)
        draw(context, state)
    }

    private fun today() = WidgetState.dayOf(System.currentTimeMillis())

    private fun hourNow() = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)

    /** A play the recorder stored ([newPlay]) or more time of one, a [video] app's held until it is known as a song */
    fun played(context: Context, addMs: Long, newPlay: Boolean, artist: String, title: String, video: Boolean) {
        val (day, hour) = today() to hourNow()
        val key = PlayRecorder.key(artist, title)
        worker.execute {
            when (if (video) verdictOf(context, key) else true) {
                true -> load(context).withPlay(day, addMs, newPlay, hour).let { state ->
                    save(context, state)
                    draw(context, state)
                }
                false -> {}
                null -> heldPlays[key] = heldPlays[key]?.let { (ms, new, at) -> Triple(ms + addMs, new || newPlay, at) }
                    ?: Triple(addMs, newPlay, hour)
            }
        }
    }

    /** The music app went away: the song played last stays, no longer playing */
    fun stopped(context: Context) {
        val at = System.currentTimeMillis()
        held?.playing = false
        change(context) { if (it.playing) it.copy(playing = false, at = at) else it }
    }

    /** The song the recorder follows changed, or started or stopped playing: its cover color while it plays */
    fun nowPlaying(context: Context, artist: String, title: String, playing: Boolean, metadata: MediaMetadata?, video: Boolean) {
        val album = metadata?.getString(MediaMetadata.METADATA_KEY_ALBUM) ?: ""
        // None while covers are off or this one is blocked (CoverRule)
        val picture = if (!CoverRule.allowed(context, artist, album, title)) null
            else metadata?.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
                ?: metadata?.getBitmap(MediaMetadata.METADATA_KEY_ART)
        // Copied at once, as the music app may recycle its picture once the song changes
        val copy = picture?.let(::square)
        val at = System.currentTimeMillis()
        val key = PlayRecorder.key(artist, title)
        worker.execute {
            // No picture from the music app (Spotify gives a paused song's only once it plays): the one kept from an
            // earlier play of it, the music app's own coming later in its place
            val found = copy ?: if (coverOf == "$artist|$title" && cover != null) null
                else DeviceCovers.find(context, artist, album, title)?.let(::square)
            val known = if (video) verdictOf(context, key) else true
            if (known != true) {
                // A video not known as a song yet waits for the catalog, and one known not to be is never shown. The
                // song shown before is no longer the one playing.
                held = if (known == null) {
                    val before = held?.takeIf { PlayRecorder.key(it.artist, it.title) == key }
                    Held(artist, title, playing, found ?: before?.cover, before?.at ?: at).also { SongCheck.ask(context, artist, title) }
                } else {
                    null
                }
                val state = load(context)
                if (state.playing) {
                    val stopped = state.copy(playing = false, at = at)
                    save(context, stopped)
                    draw(context, stopped)
                }
                return@execute
            }
            held = null
            val state = shown(context, load(context), artist, title, playing, found, at)
            save(context, state)
            draw(context, state)
        }
    }

    /** [state] showing the song the recorder follows, with its cover and its cover's color */
    private fun shown(context: Context, state: WidgetState, artist: String, title: String, playing: Boolean, copy: Bitmap?, at: Long): WidgetState {
        val same = state.title == title && state.artist == artist
        // A new song without its picture yet shows none rather than the one before's, its picture coming after
        if (!same || copy != null) keepCover(context, "$artist|$title", copy)
        // The same song found paused again (the recorder looking once more) keeps the time it stopped at
        return state.copy(title = title, artist = artist, playing = playing,
            at = if (same && !playing && !state.playing && state.at > 0) state.at else at,
            mood = if (copy != null) moodOf(copy) else if (same) state.mood else null)
    }

    /**
     * What the app knows when its data is fresh: today's plays of both devices ([uids], so the phone's plays not sent
     * yet are added once), the streak, the last play, yesterday's most played song, the language and the theme
     */
    fun fromApp(context: Context, values: Map<*, *>) {
        val uids = (values["uids"] as? List<*>)?.map { it.toString() }?.toSet() ?: emptySet()
        val day = values["date"] as? String ?: today()
        // The phone's plays of today not in Supabase yet, as the app's numbers do not have them
        val pending = try {
            PlayStore(context).unsynced().filter { play ->
                play["uid"] !in uids && WidgetState.dayOf(utcMillis(play["played_at"] as String)) == day &&
                    // A video app's play counts once the catalog knows it as a song
                    (!MusicApps.video(play["app"] as? String) ||
                        verdictOf(context, PlayRecorder.key("${play["artist"]}", "${play["name"]}")) == true)
            }
        } catch (_: Exception) {
            emptyList()
        }
        val slices = ((values["slices"] as? List<*>)?.map { (it as Number).toInt() } ?: List(WidgetState.SLICES) { 0 })
            .toMutableList()
        for (play in pending) {
            val hour = Calendar.getInstance().apply { timeInMillis = utcMillis(play["played_at"] as String) }
                .get(Calendar.HOUR_OF_DAY)
            slices[hour / 4] += 1
        }
        // The layout's widgets as the app drew them for each size placed
        val look = values["look"] as? Map<*, *>
        val designs = (look?.get("designs") as? List<*>)?.let { if (it.isEmpty()) "" else JSONArray(it).toString() }
        val lastCover = values["lastCover"] as? String ?: ""
        change(context) { state ->
            val lastAt = (values["lastAt"] as? Number)?.toLong() ?: 0L
            // The app's last play is a computer's or older one: it shows while nothing plays here since
            val takeLast = !state.playing && lastAt > state.at
            val sameSong = takeLast && state.title == values["lastTitle"] && state.artist == values["lastArtist"]
            state.copy(
                date = day,
                plays = ((values["plays"] as? Number)?.toInt() ?: 0) + pending.size,
                ms = ((values["ms"] as? Number)?.toLong() ?: 0L) + pending.sumOf { (it["ms_played"] as Number).toLong() },
                slices = slices,
                streak = (values["streak"] as? Number)?.toInt() ?: 0,
                streakThrough = values["streakThrough"] as? String ?: "",
                yesterdayTop = values["yesterdayTop"] as? String ?: "",
                language = values["language"] as? String ?: state.language,
                dark = values["dark"] as? Boolean ?: state.dark,
                title = if (takeLast) values["lastTitle"] as? String ?: state.title else state.title,
                artist = if (takeLast) values["lastArtist"] as? String ?: state.artist else state.artist,
                at = if (takeLast) lastAt else state.at,
                mood = if (takeLast && !sameSong) null else state.mood,
                layout = look?.get("layout") as? String ?: state.layout,
                designs = designs ?: state.designs,
            ).also { shown ->
                // The song shown without its picture (a computer's play, or one whose picture never came): the one kept
                // from an earlier play here, else the app's
                if (shown.title == values["lastTitle"] && shown.artist == values["lastArtist"] && coverFor(context, shown) == null) {
                    (DeviceCovers.find(context, shown.artist, values["lastAlbum"] as? String ?: "", shown.title)?.let(::square)
                        ?: lastCover.takeIf { it.isNotEmpty() }?.let(::fetchCover))
                        ?.let { keepCover(context, songKey(shown), it) }
                } else if (takeLast && !sameSong) {
                    keepCover(context, songKey(shown), null)
                }
            }
        }
    }

    private fun utcMillis(text: String): Long = try {
        SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }
            .parse(text.take(19))?.time ?: 0L
    } catch (_: Exception) {
        0L
    }

    /** Draws every widget placed again, as the launcher asks too (onUpdate) */
    fun redraw(context: Context) = worker.execute { draw(context, load(context)) }

    /**
     * The launcher's own call (placed, every half hour, after the app was updated): the recorder is brought back too
     * if Android left it unbound, as it does after an update or once Honor closed the process, so the widget follows
     * the songs again without the app opened
     */
    fun launcherUpdate(context: Context) {
        try {
            ListenerKeeper.revive(context)
            ListenerKeeper.schedule(context)
        } catch (_: Exception) {
        }
        PlayRecorder.poke()
        redraw(context)
    }

    /** A widget's size on the home screen in dp, as the launcher tells it (0 before it has) */
    private fun sizeOf(manager: AppWidgetManager, id: Int): Pair<Int, Int> {
        val options = manager.getAppWidgetOptions(id)
        return options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) to options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
    }

    /** Which widget a Songlog widget is at its width: made narrow, it turns into the Today widget */
    private fun kindOf(width: Int) = if (width in 1 until 200) "today" else "main"

    /** The widgets placed and their sizes ({kind, w, h}), for the app to draw the layout's chrome at */
    fun sizes(context: Context): List<Map<String, Any>> {
        val manager = AppWidgetManager.getInstance(context)
        val found = mutableListOf<Map<String, Any>>()
        for (id in manager.getAppWidgetIds(ComponentName(context, SonglogWidgetProvider::class.java))) {
            val (w, h) = sizeOf(manager, id)
            if (w > 0 && h > 0) found += mapOf("kind" to kindOf(w), "w" to w, "h" to h)
        }
        for (id in manager.getAppWidgetIds(ComponentName(context, TodayWidgetProvider::class.java))) {
            val (w, h) = sizeOf(manager, id)
            if (w > 0 && h > 0) found += mapOf("kind" to "today", "w" to w, "h" to h)
        }
        return found.distinct()
    }

    private fun draw(context: Context, state: WidgetState) {
        val manager = AppWidgetManager.getInstance(context)
        for (id in manager.getAppWidgetIds(ComponentName(context, SonglogWidgetProvider::class.java))) {
            val (w, h) = sizeOf(manager, id)
            val views = picture(context, state, kindOf(w), w, h) ?: if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                // Made narrow on the home screen, it turns into the Today widget
                RemoteViews(mapOf(SizeF(110f, 110f) to todayViews(context, state), SizeF(250f, 110f) to main(context, state)))
            } else {
                main(context, state)
            }
            manager.updateAppWidget(id, views)
        }
        for (id in manager.getAppWidgetIds(ComponentName(context, TodayWidgetProvider::class.java))) {
            val (w, h) = sizeOf(manager, id)
            manager.updateAppWidget(id, picture(context, state, "today", w, h) ?: todayViews(context, state))
        }
    }

    // The recipes read once from the state, again when the app sends new ones
    private var designs: Pair<String, JSONArray>? = null

    /** The layout's widget as one picture (WidgetPicture.kt), none for Classic or before the app sent its recipes */
    private fun picture(context: Context, state: WidgetState, kind: String, w: Int, h: Int): RemoteViews? {
        if (state.designs.isEmpty() || state.layout == "klasik") return null
        val list = designs?.takeIf { it.first == state.designs }?.second ?: try {
            JSONArray(state.designs).also { designs = state.designs to it }
        } catch (_: Exception) {
            return null
        }
        val design = WidgetPicture.pick(list, kind, w, h) ?: return null
        val day = today()
        val song = state.showsSong(day)
        val words = state.words(day, clock(state.at))
        val bitmap = try {
            WidgetPicture.draw(context, design, words, if (song) setOf("title", "artist") else emptySet(), state.language,
                state.playing && song, song, state.on(day).slices, coverFor(context, state))
        } catch (_: Exception) {
            null
        } ?: return null
        dump(context, kind, bitmap)
        val views = RemoteViews(context.packageName, R.layout.widget_picture)
        views.setImageViewBitmap(R.id.widget_picture, bitmap)
        views.setContentDescription(R.id.widget_picture,
            if (kind == "today") "${words["todayLabel"]} ${words["todayValue"]}, ${words["todayPlays"]}"
            else "${words["caption"]}: ${words["title"]}, ${words["artist"]}")
        views.setOnClickPendingIntent(R.id.widget_root, opener(context))
        return views
    }

    /** With a file named widget-dump in the app's external files, each widget drawn is saved beside it, to look at */
    private fun dump(context: Context, kind: String, bitmap: Bitmap) {
        val folder = context.getExternalFilesDir(null) ?: return
        if (!java.io.File(folder, "widget-dump").exists()) return
        try {
            java.io.File(folder, "widget-$kind.png").outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        } catch (_: Exception) {
        }
    }

    /** The plain card's colors in the app's brightness */
    private fun colors(state: WidgetState): Colors = if (state.dark) DARK else LIGHT

    /** Whether the card turns to the playing song's cover color */
    private fun moodShown(state: WidgetState) = state.playing && state.mood != null

    /** The card's ground in one color, the cover's while a song plays */
    private fun paintGround(views: RemoteViews, color: Int) {
        views.setImageViewResource(R.id.widget_ground, R.drawable.widget_ground)
        views.setInt(R.id.widget_ground, "setColorFilter", color)
    }

    /** The ground, inner box, text, muted and caption colors of the card, the cover's while a song plays */
    private fun palette(state: WidgetState): Colors {
        val plain = colors(state)
        val mood = state.mood?.takeIf { moodShown(state) } ?: return plain
        val hue = WidgetState.hueOf(mood)
        fun tone(saturation: Float, lightness: Float) = WidgetState.hsl(hue, saturation, lightness)
        return if (state.dark) {
            Colors(tone(0.25f, 0.18f), tone(0.22f, 0.25f), Color.WHITE, tone(0.25f, 0.85f), tone(0.45f, 0.78f))
        } else {
            Colors(tone(0.30f, 0.88f), tone(0.30f, 0.94f), tone(0.35f, 0.12f), tone(0.25f, 0.28f), tone(0.5f, 0.27f))
        }
    }

    private fun opener(context: Context): PendingIntent = PendingIntent.getActivity(
        context, 0, Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun main(context: Context, state: WidgetState): RemoteViews {
        val day = today()
        val shown = state.on(day)
        val language = state.language
        val colors = palette(state)
        val views = RemoteViews(context.packageName, R.layout.widget_main)
        paintGround(views, colors.ground)
        views.setInt(R.id.widget_box_today, "setColorFilter", colors.box)
        views.setInt(R.id.widget_box_streak, "setColorFilter", colors.box)
        if (!state.showsSong(day)) {
            // A day without plays yet: yesterday's song in place of the one played last
            views.setViewVisibility(R.id.widget_cover, View.GONE)
            views.setTextViewText(R.id.widget_caption, WidgetState.text(language, "today"))
            views.setTextViewText(R.id.widget_title, WidgetState.text(language, "none"))
            views.setTextViewText(R.id.widget_subtitle,
                if (shown.yesterdayTop.isNotEmpty()) WidgetState.text(language, "yesterday", "song" to shown.yesterdayTop) else "")
            views.setTextColor(R.id.widget_caption, colors.muted)
        } else {
            views.setViewVisibility(R.id.widget_cover, View.VISIBLE)
            views.setImageViewBitmap(R.id.widget_cover,
                coverFor(context, state)?.let { rounded(Bitmap.createScaledBitmap(it, COVER_PX, COVER_PX, true)) }
                    ?: placeholder(colors.box))
            val caption = if (state.playing) WidgetState.text(language, "now")
                else "${WidgetState.text(language, "last")} · ${clock(state.at)}"
            views.setTextViewText(R.id.widget_caption, caption)
            views.setTextViewText(R.id.widget_title, state.title)
            views.setTextViewText(R.id.widget_subtitle, state.artist)
            views.setTextColor(R.id.widget_caption, if (state.playing) colors.accent else colors.muted)
        }
        views.setTextColor(R.id.widget_title, colors.text)
        views.setTextColor(R.id.widget_subtitle, colors.muted)
        views.setTextViewText(R.id.widget_today_label, WidgetState.text(language, "today"))
        views.setTextViewText(R.id.widget_today_value,
            if (shown.plays == 0) "—" else WidgetState.duration(language, shown.ms))
        views.setTextViewText(R.id.widget_streak_label, WidgetState.text(language, "streak"))
        val streak = shown.streakOn(day)
        views.setTextViewText(R.id.widget_streak_value,
            if (streak == 0) "—" else WidgetState.days(language, streak))
        views.setTextColor(R.id.widget_today_label, colors.muted)
        views.setTextColor(R.id.widget_streak_label, colors.muted)
        views.setTextColor(R.id.widget_today_value, colors.text)
        views.setTextColor(R.id.widget_streak_value, if (state.playing && state.mood != null) colors.text else colors.accent)
        views.setOnClickPendingIntent(R.id.widget_root, opener(context))
        return views
    }

    private fun todayViews(context: Context, state: WidgetState): RemoteViews {
        val shown = state.on(today())
        val language = state.language
        val colors = colors(state)
        val views = RemoteViews(context.packageName, R.layout.widget_today)
        paintGround(views, colors.ground)
        views.setTextViewText(R.id.widget_today_label, WidgetState.text(language, "today"))
        views.setTextViewText(R.id.widget_today_value,
            if (shown.plays == 0) "—" else WidgetState.duration(language, shown.ms))
        views.setTextViewText(R.id.widget_today_plays,
            if (shown.plays == 0) WidgetState.text(language, "none") else WidgetState.plays(language, shown.plays))
        views.setImageViewBitmap(R.id.widget_slices, slices(shown.slices, colors))
        views.setTextColor(R.id.widget_today_label, colors.muted)
        views.setTextColor(R.id.widget_today_value, colors.text)
        views.setTextColor(R.id.widget_today_plays, colors.muted)
        views.setOnClickPendingIntent(R.id.widget_root, opener(context))
        return views
    }

    private fun clock(millis: Long): String =
        if (millis == 0L) "" else SimpleDateFormat("HH:mm", Locale.US).format(java.util.Date(millis))

    /** The cover with rounded corners, as the app draws covers */
    private fun rounded(source: Bitmap): Bitmap {
        val out = Bitmap.createBitmap(COVER_PX, COVER_PX, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        canvas.clipPath(Path().apply {
            addRoundRect(RectF(0f, 0f, COVER_PX.toFloat(), COVER_PX.toFloat()), COVER_CORNER, COVER_CORNER, Path.Direction.CW)
        })
        canvas.drawBitmap(source, 0f, 0f, paint)
        return out
    }

    private fun placeholder(color: Int): Bitmap {
        val out = Bitmap.createBitmap(COVER_PX, COVER_PX, Bitmap.Config.ARGB_8888)
        Canvas(out).drawRoundRect(RectF(0f, 0f, COVER_PX.toFloat(), COVER_PX.toFloat()), COVER_CORNER, COVER_CORNER,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color })
        return out
    }

    /** Today's four hour slices as columns, a slice without plays as a low grey bar */
    private fun slices(counts: List<Int>, colors: Colors): Bitmap {
        val (width, height, gap) = Triple(390, 60, 9)
        val out = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val most = (counts.maxOrNull() ?: 0).coerceAtLeast(1)
        val bar = (width - gap * (counts.size - 1)).toFloat() / counts.size
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        for ((index, count) in counts.withIndex()) {
            val tall = if (count == 0) 9f else 15f + (height - 15f) * count / most
            paint.color = if (count == 0) colors.box else colors.accent
            val left = index * (bar + gap)
            canvas.drawRoundRect(RectF(left, height - tall, left + bar, height.toFloat()), 6f, 6f, paint)
        }
        return out
    }

    /** The cover's own color (WidgetState.moodOf) from its pixels */
    fun moodOf(picture: Bitmap): Int? {
        val small = Bitmap.createScaledBitmap(picture, 16, 16, true)
        return WidgetState.moodOf(IntArray(16 * 16) { small.getPixel(it % 16, it / 16) })
    }
}

/** Songlog, 4 x 2: the song playing or played last, today and the streak */
class SonglogWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = SonglogWidget.launcherUpdate(context)

    // Resized on the home screen: drawn again from the nearest recipe until the app draws one for the new size
    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        SonglogWidget.redraw(context)
}

/** Today, 2 x 2: today's time and plays by four hour slices */
class TodayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = SonglogWidget.launcherUpdate(context)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        SonglogWidget.redraw(context)
}
