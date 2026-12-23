package com.songlog.app

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

/** The video title rules of MusicApps.kt against the cases the desktop app's tests and catalog_test.dart share */
class MusicAppsTest {
    // Run from mobile/android/app, the shared cases are in the repository's tests folder
    private val titles = JSONObject(File("../../../tests/video_titles.json").readText())

    private fun rows(name: String): List<JSONArray> = titles.getJSONArray(name).let { list ->
        (0 until list.length()).map { list.getJSONArray(it) }
    }

    @Test
    fun videoNamesAreMadePlainAsOnTheDesktop() {
        for (row in rows("clean")) {
            val (artist, title) = row.getString(0) to row.getString(1)
            assertEquals(title, row.getString(2) to row.getString(3), MusicApps.clean("ytmusic", artist, title))
        }
    }

    @Test
    fun aTitleShorterThanADashIsKept() {
        // An app's session with an empty or very short title crashed the listener (2026-12-23)
        for (title in listOf("", "a", "ab")) {
            assertEquals("Artist" to title, MusicApps.clean("ytmusic", "Artist", title))
        }
    }

    @Test
    fun spotifyKeepsItsOwnNames() {
        assertEquals("A - Topic" to "Song (Official Video)", MusicApps.clean("spotify", "A - Topic", "Song (Official Video)"))
    }

    @Test
    fun mashupsAndMedleysAreSkippedAsOnTheDesktop() {
        for (row in rows("skipped")) {
            assertEquals(row.getString(0), row.getBoolean(1), MusicApps.skipped("ytmusic", row.getString(0)))
        }
        assertEquals(false, MusicApps.skipped("spotify", "Linkin Park vs. Eminem"))
    }
}
