package com.songlog.app

import java.util.Calendar
import java.util.Locale
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * What the home screen widgets show (SonglogWidget.kt, chosen on the canvas as W1: the app's card, in the playing
 * song's cover color while it plays): today's plays and time, the streak, and the song playing or played last. The
 * app writes the whole of it when its data is fresh (both devices' plays, from Supabase), and the play recorder adds
 * each play recorded on the phone in between, so the widget moves without the app open. Kept free of Android so the
 * sums are tested on their own (WidgetStateTest).
 */
data class WidgetState(
    /** The day today's numbers are of, "2026-12-24" */
    val date: String = "",
    val plays: Int = 0,
    val ms: Long = 0,
    /** Today's plays in each four hour slice, 00-04 first (the 2 x 2 widget's columns) */
    val slices: List<Int> = List(SLICES) { 0 },
    /** Days in a row with a play, up to [streakThrough] (today, or yesterday while today has none yet) */
    val streak: Int = 0,
    val streakThrough: String = "",
    /** The song playing or played last, playing or not, and when it last changed (epoch milliseconds) */
    val title: String = "",
    val artist: String = "",
    val playing: Boolean = false,
    val at: Long = 0,
    /** The playing song's cover color, as 0xAARRGGBB, null for the plain card */
    val mood: Int? = null,
    /** Yesterday's most played song, for a day without plays yet */
    val yesterdayTop: String = "",
    val language: String = "en",
    val dark: Boolean = true,
    /**
     * The layout chosen in the app and its widgets as the app drew them (WidgetPicture.kt): a JSON list of each
     * widget size's chrome pictures and where its cover, bars and words go, empty for Classic's plain card
     */
    val layout: String = "",
    val designs: String = "",
) {
    /** The numbers as of [today] ("2026-12-24"): a state of an earlier day has none yet */
    fun on(today: String): WidgetState =
        if (date == today) this else copy(date = today, plays = 0, ms = 0, slices = List(SLICES) { 0 })

    /** A play recorded on the phone ([newPlay]) at [hour] or more time of one, counted into [today] and the streak */
    fun withPlay(today: String, addMs: Long, newPlay: Boolean, hour: Int): WidgetState {
        val day = on(today)
        if (!newPlay) return day.copy(ms = day.ms + addMs.coerceAtLeast(0))
        val slices = day.slices.mapIndexed { index, count -> if (index == hour.coerceIn(0, 23) / 4) count + 1 else count }
        val (streak, through) = when (streakThrough) {
            today -> streak to streakThrough
            dayBefore(today) -> streak + 1 to today
            else -> 1 to today
        }
        return day.copy(plays = day.plays + 1, ms = day.ms + addMs.coerceAtLeast(0), slices = slices, streak = streak,
            streakThrough = through)
    }

    /**
     * Whether the card shows a song: one playing, or one played or paused [today] (counted or not, as a song stopped
     * before 30 seconds is still the one last played). Without one it says nothing was played yet today.
     */
    fun showsSong(today: String): Boolean = title.isNotEmpty() && (playing || (at > 0 && dayOf(at) == today))

    /** The streak as it stands [today]: lost once a whole day went by without a play */
    fun streakOn(today: String): Int = if (streakThrough == today || streakThrough == dayBefore(today)) streak else 0

    /**
     * The words a layout's widget lays on its chrome as of [today], by the names the app's recipe gives them; [clock]
     * is the time the song played last was paused or ended ("21:04")
     */
    fun words(today: String, clock: String): Map<String, String> {
        val shown = on(today)
        val song = showsSong(today)
        val state = text(language, if (!song) "today" else if (playing) "now" else "last")
        val time = if (song && !playing) clock else ""
        val streak = shown.streakOn(today)
        return mapOf(
            "caption" to if (time.isEmpty()) state else "$state · $time",
            "state" to state,
            "clock" to time,
            "title" to if (song) title else text(language, "none"),
            "artist" to if (song) artist else if (yesterdayTop.isNotEmpty()) text(language, "yesterday", "song" to yesterdayTop) else "",
            "todayLabel" to text(language, "today"),
            "todayValue" to if (shown.plays == 0) "—" else duration(language, shown.ms),
            "todayPlays" to if (shown.plays == 0) text(language, "none") else plays(language, shown.plays),
            "playsCount" to shown.plays.toString(),
            "streakLabel" to text(language, "streak"),
            "streakValue" to if (streak == 0) "—" else days(language, streak),
            "streakCount" to streak.toString(),
        )
    }

    companion object {
        const val SLICES = 6

        /** The local day of a moment, "2026-12-24" */
        fun dayOf(millis: Long): String {
            val at = Calendar.getInstance().apply { timeInMillis = millis }
            return String.format(Locale.US, "%04d-%02d-%02d", at.get(Calendar.YEAR), at.get(Calendar.MONTH) + 1,
                at.get(Calendar.DAY_OF_MONTH))
        }

        /** The day before a day, "2026-12-23" for "2026-12-24" */
        fun dayBefore(day: String): String {
            val (year, month, date) = day.split("-").map { it.toInt() }
            val at = Calendar.getInstance().apply {
                clear()
                set(year, month - 1, date, 12, 0)
                add(Calendar.DAY_OF_MONTH, -1)
            }
            return dayOf(at.timeInMillis)
        }

        /** A color's hue in degrees */
        fun hueOf(color: Int): Float {
            val (r, g, b) = channels(color)
            val (most, least) = maxOf(r, g, b) to minOf(r, g, b)
            if (most == least) return 0f
            val d = most - least
            val hue = when (most) {
                r -> ((g - b) / d) % 6
                g -> (b - r) / d + 2
                else -> (r - g) / d + 4
            } * 60
            return ((hue + 360) % 360).toFloat()
        }

        private fun channels(color: Int) =
            Triple(((color shr 16) and 0xff) / 255.0, ((color shr 8) and 0xff) / 255.0, (color and 0xff) / 255.0)

        /** An opaque color from hue (degrees), saturation and lightness (0 to 1) */
        fun hsl(hue: Float, saturation: Float, lightness: Float): Int {
            val c = (1 - abs(2 * lightness - 1)) * saturation
            val x = c * (1 - abs((hue / 60) % 2 - 1))
            val m = lightness - c / 2
            val (r, g, b) = when ((hue / 60).toInt() % 6) {
                0 -> Triple(c, x, 0f)
                1 -> Triple(x, c, 0f)
                2 -> Triple(0f, c, x)
                3 -> Triple(0f, x, c)
                4 -> Triple(x, 0f, c)
                else -> Triple(c, 0f, x)
            }
            fun byte(v: Float) = ((v + m) * 255).roundToInt().coerceIn(0, 255)
            return (0xff shl 24) or (byte(r) shl 16) or (byte(g) shl 8) or byte(b)
        }

        /**
         * A cover's own color from its pixels (as 0xAARRGGBB): the hue its colorful pixels lean to, each counted by
         * how colorful it is, none for a grey or black and white cover
         */
        fun moodOf(pixels: IntArray): Int? {
            var (x, y, weight) = Triple(0.0, 0.0, 0.0)
            for (pixel in pixels) {
                val (r, g, b) = channels(pixel)
                val (most, least) = maxOf(r, g, b) to minOf(r, g, b)
                val chroma = most - least
                // How colorful: the chroma, which is low for greys, blacks and whites alike
                if (chroma < 0.08) continue
                val angle = Math.toRadians(hueOf(pixel).toDouble())
                x += cos(angle) * chroma
                y += sin(angle) * chroma
                weight += chroma
            }
            if (weight < pixels.size * 0.03 || sqrt(x * x + y * y) < weight * 0.3) return null
            val hue = ((Math.toDegrees(atan2(y, x)) + 360) % 360).toFloat()
            return hsl(hue, 0.5f, 0.4f)
        }

        private val TEXTS = mapOf(
            "en" to mapOf(
                "now" to "NOW PLAYING", "last" to "LAST PLAYED", "today" to "TODAY", "streak" to "STREAK",
                "day" to "{n} day", "days" to "{n} days", "play" to "{n} play", "plays" to "{n} plays",
                "none" to "Nothing played yet today", "yesterday" to "Yesterday's most played was {song}",
                "next" to "Play today to make it {n}", "start" to "Play a song to start one",
                "hours" to "{h} h", "hoursMinutes" to "{h} h {m} min", "minutes" to "{m} min",
                "streakDays" to "days in a row",
            ),
            "tr" to mapOf(
                "now" to "ŞU AN ÇALIYOR", "last" to "SON ÇALAN", "today" to "BUGÜN", "streak" to "SERİ",
                "day" to "{n} gün", "days" to "{n} gün", "play" to "{n} çalma", "plays" to "{n} çalma",
                "none" to "Bugün henüz dinlemedin", "yesterday" to "Dün en çok {song} çaldı",
                "next" to "Bugün dinlersen {n} olur", "start" to "Bir şarkı çal, seri başlasın",
                "hours" to "{h} sa", "hoursMinutes" to "{h} sa {m} dk", "minutes" to "{m} dk",
                "streakDays" to "gündür her gün",
            ),
        )

        /** One of the widget's texts in the app's language, with its {n}, {h}, {m} or {song} filled in */
        fun text(language: String, key: String, vararg values: Pair<String, Any>): String {
            var found = (TEXTS[language] ?: TEXTS.getValue("en"))[key] ?: key
            for ((name, value) in values) found = found.replace("{$name}", value.toString())
            return found
        }

        /** "1 sa 12 dk", "45 dk", "2 sa": a play under a minute counts as a minute rather than as none */
        fun duration(language: String, ms: Long): String {
            val minutes = if (ms in 1 until 60_000) 1 else ms / 60_000
            val (hours, rest) = minutes / 60 to minutes % 60
            return when {
                hours == 0L -> text(language, "minutes", "m" to rest)
                rest == 0L -> text(language, "hours", "h" to hours)
                else -> text(language, "hoursMinutes", "h" to hours, "m" to rest)
            }
        }

        fun plays(language: String, count: Int) = text(language, if (count == 1) "play" else "plays", "n" to count)

        fun days(language: String, count: Int) = text(language, if (count == 1) "day" else "days", "n" to count)
    }
}
