package com.songlog.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

/** The home screen widgets' sums (WidgetState.kt), without Android */
class WidgetStateTest {
    @Test
    fun aNewDayStartsFromNothing() {
        val yesterday = WidgetState(date = "2026-12-23", plays = 40, ms = 7_200_000, slices = listOf(1, 2, 3, 4, 5, 6))
        val today = yesterday.on("2026-12-24")
        assertEquals(0, today.plays)
        assertEquals(0L, today.ms)
        assertEquals(List(6) { 0 }, today.slices)
        assertEquals(yesterday, yesterday.on("2026-12-23"))
    }

    @Test
    fun aPlayCountsIntoTodayItsSliceAndTheStreak() {
        val state = WidgetState(date = "2026-12-24", plays = 3, ms = 600_000, streak = 26, streakThrough = "2026-12-23")
            .withPlay("2026-12-24", 200_000, newPlay = true, hour = 18)
        assertEquals(4, state.plays)
        assertEquals(800_000L, state.ms)
        assertEquals(listOf(0, 0, 0, 0, 1, 0), state.slices)
        assertEquals(27, state.streak)
        assertEquals("2026-12-24", state.streakThrough)
        // A second play the same day leaves the streak as it is, more time of a play counts no new play
        val again = state.withPlay("2026-12-24", 100_000, newPlay = true, hour = 19).withPlay("2026-12-24", 50_000, false, 19)
        assertEquals(27, again.streak)
        assertEquals(5, again.plays)
        assertEquals(950_000L, again.ms)
    }

    @Test
    fun aStreakBrokenByAWholeDayStartsAgain() {
        val state = WidgetState(streak = 26, streakThrough = "2026-12-21").withPlay("2026-12-24", 60_000, true, 9)
        assertEquals(1, state.streak)
        assertEquals(0, WidgetState(streak = 26, streakThrough = "2026-12-21").streakOn("2026-12-24"))
        assertEquals(26, WidgetState(streak = 26, streakThrough = "2026-12-23").streakOn("2026-12-24"))
    }

    @Test
    fun aSongPausedTodayStaysEvenWithoutACountedPlay() {
        val now = System.currentTimeMillis()
        val today = WidgetState.dayOf(now)
        // Played under 30 seconds, then paused: no play counted, the song stays as the one played last
        assert(WidgetState(title = "Snuff", artist = "Slipknot", playing = false, at = now).showsSong(today))
        assert(WidgetState(title = "Snuff", playing = true, at = now - 3 * 86_400_000L).showsSong(today))
        // Paused yesterday: today has nothing yet
        assert(!WidgetState(title = "Snuff", playing = false, at = now - 2 * 86_400_000L).showsSong(today))
        assert(!WidgetState().showsSong(today))
    }

    @Test
    fun theDayBeforeAcrossMonthsAndYears() {
        assertEquals("2026-12-23", WidgetState.dayBefore("2026-12-24"))
        assertEquals("2026-11-30", WidgetState.dayBefore("2026-12-01"))
        assertEquals("2026-12-31", WidgetState.dayBefore("2027-01-01"))
    }

    @Test
    fun durationsInBothLanguages() {
        assertEquals("1 sa 12 dk", WidgetState.duration("tr", 72 * 60_000L))
        assertEquals("45 dk", WidgetState.duration("tr", 45 * 60_000L))
        assertEquals("1 dk", WidgetState.duration("tr", 45_000L))
        assertEquals("2 sa", WidgetState.duration("tr", 120 * 60_000L))
        assertEquals("1 h 12 min", WidgetState.duration("en", 72 * 60_000L))
        assertEquals("1 play", WidgetState.plays("en", 1))
        assertEquals("26 gün", WidgetState.days("tr", 26))
        assertEquals("Bugün dinlersen 27 olur", WidgetState.text("tr", "next", "n" to 27))
    }

    @Test
    fun aCoverColorAndNoneForGrey() {
        val red = IntArray(256) { 0xFFC0392B.toInt() }
        val mood = WidgetState.moodOf(red)
        assertNotNull(mood)
        val hue = WidgetState.hueOf(mood!!)
        assert(hue < 15 || hue > 345) { "red hue was $hue" }
        assertNull(WidgetState.moodOf(IntArray(256) { 0xFF808080.toInt() }))
        assertNull(WidgetState.moodOf(IntArray(256) { if (it % 2 == 0) 0xFF000000.toInt() else 0xFFFFFFFF.toInt() }))
    }

    @Test
    fun hslRoundTrips() {
        val green = WidgetState.hsl(140f, 0.5f, 0.4f)
        assertEquals(140f, WidgetState.hueOf(green), 2f)
    }

    @Test
    fun theLayoutsWordsComeFromTheState() {
        val now = System.currentTimeMillis()
        val today = WidgetState.dayOf(now)
        val paused = WidgetState(date = today, plays = 18, ms = 4_320_000, streak = 27, streakThrough = today, title = "Sonne",
            artist = "Rammstein", playing = false, at = now, language = "tr").words(today, "21:04")
        assertEquals("SON ÇALAN · 21:04", paused["caption"])
        assertEquals("21:04", paused["clock"])
        assertEquals("Sonne", paused["title"])
        assertEquals("1 sa 12 dk", paused["todayValue"])
        assertEquals("18", paused["playsCount"])
        assertEquals("27 gün", paused["streakValue"])
        val playing = WidgetState(title = "Sonne", playing = true, at = now, language = "en").words(today, "21:04")
        assertEquals("NOW PLAYING", playing["caption"])
        assertEquals("", playing["clock"])
        assertEquals("—", playing["todayValue"])
        assertEquals("0", playing["streakCount"])
        val nothing = WidgetState(language = "en", yesterdayTop = "Snuff").words(today, "")
        assertEquals("TODAY", nothing["state"])
        assertEquals("Nothing played yet today", nothing["title"])
        assertEquals("Yesterday's most played was Snuff", nothing["artist"])
    }
}
