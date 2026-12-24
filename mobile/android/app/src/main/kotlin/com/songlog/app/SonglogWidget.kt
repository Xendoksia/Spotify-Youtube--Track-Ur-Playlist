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

    // Covers are scaled and widgets redrawn away from the recorder's thread, one at a time
    private val worker = Executors.newSingleThreadExecutor()

    @Volatile
    private var cover: Bitmap? = null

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
                themeColors = json.optJSONArray("themeColors")?.let { array -> List(array.length()) { array.optInt(it) } }
                    ?: emptyList(),
                mainGround = json.optString("mainGround"), todayGround = json.optString("todayGround"),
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
            put("layout", state.layout); put("themeColors", JSONArray(state.themeColors))
            put("mainGround", state.mainGround); put("todayGround", state.todayGround)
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

    /** A play the recorder stored ([newPlay]) or more time of one */
    fun played(context: Context, addMs: Long, newPlay: Boolean) {
        val (day, hour) = today() to hourNow()
        change(context) { it.withPlay(day, addMs, newPlay, hour) }
    }

    /** The music app went away: the song played last stays, no longer playing */
    fun stopped(context: Context) {
        val at = System.currentTimeMillis()
        change(context) { if (it.playing) it.copy(playing = false, at = at) else it }
    }

    /** The song the recorder follows changed, or started or stopped playing: its cover color while it plays */
    fun nowPlaying(context: Context, artist: String, title: String, playing: Boolean, metadata: MediaMetadata?) {
        val picture = metadata?.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
            ?: metadata?.getBitmap(MediaMetadata.METADATA_KEY_ART)
        // Copied at once, as the music app may recycle its picture once the song changes
        val copy = picture?.let {
            try {
                val side = minOf(it.width, it.height)
                Bitmap.createBitmap(it, (it.width - side) / 2, (it.height - side) / 2, side, side)
                    .let { square -> Bitmap.createScaledBitmap(square, COVER_PX, COVER_PX, true) }
            } catch (_: Exception) {
                null
            }
        }
        val at = System.currentTimeMillis()
        change(context) { state ->
            val same = state.title == title && state.artist == artist
            if (!same || copy != null) cover = copy?.let(::rounded)
            // The same song found paused again (the recorder looking once more) keeps the time it stopped at
            state.copy(title = title, artist = artist, playing = playing,
                at = if (same && !playing && !state.playing && state.at > 0) state.at else at,
                mood = if (copy != null) moodOf(copy) else if (same) state.mood else null)
        }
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
                play["uid"] !in uids && WidgetState.dayOf(utcMillis(play["played_at"] as String)) == day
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
        // The layout's look, sent with its grounds drawn when the layout or the theme changed
        val look = values["look"] as? Map<*, *>
        val lookColors = (look?.get("colors") as? Map<*, *>)?.let { colors ->
            listOf("ground", "box", "text", "muted", "accent").mapNotNull { (colors[it] as? Number)?.toInt() }
        }
        change(context) { state ->
            val lastAt = (values["lastAt"] as? Number)?.toLong() ?: 0L
            // The app's last play is a computer's or older one: it shows while nothing plays here since
            val takeLast = !state.playing && lastAt > state.at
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
                mood = if (takeLast) null else state.mood,
                layout = look?.get("layout") as? String ?: state.layout,
                themeColors = lookColors?.takeIf { it.size == 5 } ?: state.themeColors,
                mainGround = if (look != null) look["mainGround"] as? String ?: "" else state.mainGround,
                todayGround = if (look != null) look["todayGround"] as? String ?: "" else state.todayGround,
            ).also { if (takeLast) cover = null }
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

    private fun draw(context: Context, state: WidgetState) {
        val manager = AppWidgetManager.getInstance(context)
        for (id in manager.getAppWidgetIds(ComponentName(context, SonglogWidgetProvider::class.java))) {
            val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                // Made narrow on the home screen, it turns into the Today widget
                RemoteViews(mapOf(SizeF(110f, 110f) to todayViews(context, state), SizeF(250f, 110f) to main(context, state)))
            } else {
                main(context, state)
            }
            manager.updateAppWidget(id, views)
        }
        for (id in manager.getAppWidgetIds(ComponentName(context, TodayWidgetProvider::class.java))) {
            manager.updateAppWidget(id, todayViews(context, state))
        }
    }

    /** The layout's colors when the app sent them, else the plain card's */
    private fun colors(state: WidgetState): Colors {
        val theme = state.themeColors.takeIf { it.size == 5 } ?: return if (state.dark) DARK else LIGHT
        return Colors(theme[0], theme[1], theme[2], theme[3], theme[4])
    }

    /** Whether the card turns to the playing song's cover color, over the layout's ground */
    private fun moodShown(state: WidgetState) = state.playing && state.mood != null

    // The layout's grounds read once from their files, again only when a file changed
    private val grounds = mutableMapOf<String, Pair<Long, Bitmap>>()

    private fun groundPicture(path: String): Bitmap? {
        if (path.isEmpty()) return null
        val file = java.io.File(path)
        if (!file.exists()) return null
        grounds[path]?.let { (stamp, picture) -> if (stamp == file.lastModified()) return picture }
        val picture = android.graphics.BitmapFactory.decodeFile(path) ?: return null
        grounds[path] = file.lastModified() to picture
        return picture
    }

    /** The card's ground: the layout's picture, or the drawn card in one color (the cover's while a song plays) */
    private fun paintGround(views: RemoteViews, path: String, color: Int, picture: Boolean) {
        val ground = if (picture) groundPicture(path) else null
        if (ground != null) {
            views.setImageViewBitmap(R.id.widget_ground, ground)
            views.setInt(R.id.widget_ground, "setColorFilter", Color.TRANSPARENT)
        } else {
            views.setImageViewResource(R.id.widget_ground, R.drawable.widget_ground)
            views.setInt(R.id.widget_ground, "setColorFilter", color)
        }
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
        paintGround(views, state.mainGround, colors.ground, picture = !moodShown(state))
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
            views.setImageViewBitmap(R.id.widget_cover, cover ?: placeholder(colors.box))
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
        paintGround(views, state.todayGround, colors.ground, picture = true)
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
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = SonglogWidget.redraw(context)
}

/** Today, 2 x 2: today's time and plays by four hour slices */
class TodayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = SonglogWidget.redraw(context)
}
