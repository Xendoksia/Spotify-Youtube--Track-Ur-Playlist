package com.songlog.app

import android.content.Context

/**
 * Covers turned off from afar (the app's data/cover_policy.dart, which tells the rules here as it reads them): every
 * cover off, or single ones blocked by the shared cache's key ("cover:<artist>|<album>", "cover:<artist>||<song>").
 * Kept here, as the recorder keeps the music apps' covers (DeviceCovers) and the home screen widgets show them with
 * the app closed. Never told, covers show as before.
 */
object CoverRule {
    private const val PREFS = "songlog_covers"
    private const val COVERS = "covers"
    private const val BLOCKED = "blocked"

    @Volatile private var known: Pair<Boolean, Set<String>>? = null

    private fun rules(context: Context): Pair<Boolean, Set<String>> = known ?: run {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        (prefs.getBoolean(COVERS, true) to (prefs.getStringSet(BLOCKED, null) ?: emptySet()).map(::normal).toSet())
            .also { known = it }
    }

    /** Whether the rules changed */
    fun set(context: Context, covers: Boolean, blocked: List<String>): Boolean {
        val rules = covers to blocked.map(::normal).toSet()
        val changed = rules != rules(context)
        known = rules
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putBoolean(COVERS, covers).putStringSet(BLOCKED, rules.second).apply()
        return changed
    }

    /** A key as the apps build it, whatever the case and spaces it was typed with */
    fun normal(key: String): String {
        val at = key.indexOf(':')
        val kind = (if (at < 0) key else key.substring(0, at)).trim().lowercase()
        val names = if (at < 0) "" else key.substring(at + 1)
        return kind + ":" + names.split("|").joinToString("|") { PlayRecorder.textKey(it) }
    }

    /** A title without notes such as " - Remastered 2026" or " (Deluxe)", as the app's plainTitle */
    private fun plain(name: String): String {
        val plain = name.split(" - ").first().replace(Regex("\\s*(\\(.*?\\)|\\[.*?])"), "").trim()
        return if (plain.isEmpty()) name else plain
    }

    fun coversOn(context: Context) = rules(context).first

    /** Whether the cover of a song may show: covers on and neither its album's nor its own key blocked */
    fun allowed(context: Context, artist: String, album: String, title: String): Boolean {
        val (covers, blocked) = rules(context)
        if (!covers) return false
        if (blocked.isEmpty()) return true
        val keys = if (album.isEmpty()) {
            listOf("cover:" + PlayRecorder.textKey(artist) + "||" + PlayRecorder.textKey(title))
        } else {
            listOf(plain(album), album).map { "cover:" + PlayRecorder.textKey(artist) + "|" + PlayRecorder.textKey(it) }
        }
        return keys.none { it in blocked }
    }
}
