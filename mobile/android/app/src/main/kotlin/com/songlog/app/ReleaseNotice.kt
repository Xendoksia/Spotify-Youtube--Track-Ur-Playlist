package com.songlog.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * "STARSET put out a new album: revelations": once a day from 10:00, with Premium, a notification for what the most
 * played artists put out since the last one, and for the coming releases a notification on their day was asked
 * for, as the desktop app's api/releases.py alert. Checked by ListenerKeeper's job every 15 minutes; tapping it opens
 * the app on the Feed.
 *
 * What it reads Flutter keeps in its shared preferences (data/releases.dart): RELEASE_ALERT_ARTISTS (the artists'
 * Deezer ids, or without Deezer their names and MusicBrainz ids when known, empty without Premium), RELEASES_WATCH
 * (the releases asked for), ACCOUNT_PLAN and LANGUAGE. It keeps RELEASES_ALERTED (the day it last looked) and
 * RELEASES_NOTIFIED (the releases told of). Without Deezer the releases come from ListenBrainz's list of the last
 * days' releases at MusicBrainz, matched by the artist's id when known, else by its first credited name, as the
 * Feed matches them.
 */
object ReleaseNotice {
    /** In the intent of a tapped notification */
    const val EXTRA = "open_feed"

    private const val FROM_HOUR = 10
    private const val CHANNEL = "releases"
    private const val ID = 4

    /** Days looked back for releases not told of, when the phone did not look on their day */
    private const val DAYS_BACK = 3
    private const val KEEP_NOTIFIED = 200
    private val version = Regex(
        "\\b(remaster(ed)?|instrumentals?|a ?cappellas?|acapellas?|deluxe|anniversary|expanded|sped up|slowed|" +
            "karaoke|re-?recorded|commentary)\\b",
        RegexOption.IGNORE_CASE
    )

    @Volatile
    private var looking = false

    private class Found(val id: String, val artist: String, val title: String, val kind: String)

    private val kinds = mapOf("Album" to "album", "EP" to "ep", "Single" to "single")

    /** As search.dart's fold: lower case, without accents or Turkish letters, single spaces */
    private fun fold(text: String): String =
        java.text.Normalizer.normalize(text.replace("ı", "i").replace("İ", "i").lowercase(Locale.ROOT),
            java.text.Normalizer.Form.NFD)
            .replace(Regex("\\p{Mn}+"), "")
            .trim()
            .split(Regex("\\s+"))
            .joinToString(" ")

    /** The words joining two artists credited together, as releases.dart's leadNames */
    private val joined = Regex(" (?:&|x|and|with) ", RegexOption.IGNORE_CASE)

    /** An artist name's first credited artist, as models.dart's creditParts */
    private fun firstCredit(name: String): String =
        name.split(Regex(",| feat\\.? | ft\\.? ", RegexOption.IGNORE_CASE)).map { it.trim() }.firstOrNull { it.isNotEmpty() }
            ?: name

    fun check(context: Context) {
        if (Calendar.getInstance().get(Calendar.HOUR_OF_DAY) < FROM_HOUR || looking) return
        if (!WrappedNotice.allowed(context)) return
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        if (prefs.getString("flutter.ACCOUNT_PLAN", null) != "premium") return
        val today = day(Calendar.getInstance())
        if (prefs.getString("flutter.RELEASES_ALERTED", null) == today) return
        looking = true
        // The network is not used on the job's own thread
        Thread {
            try {
                look(context, prefs, today)
            } catch (_: Exception) {
                // Offline or Deezer unavailable: looked at again in a quarter of an hour
            } finally {
                looking = false
            }
        }.start()
    }

    private fun day(moment: Calendar) = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(moment.time)

    private fun look(context: Context, prefs: SharedPreferences, today: String) {
        val oldest = day(Calendar.getInstance().apply { add(Calendar.DAY_OF_MONTH, -DAYS_BACK) })
        val yesterday = day(Calendar.getInstance().apply { add(Calendar.DAY_OF_MONTH, -1) })
        val last = prefs.getString("flutter.RELEASES_ALERTED", null)
        val since = if (last == null) yesterday else maxOf(last, oldest)
        val found = mutableListOf<Found>()
        val artists = JSONArray(prefs.getString("flutter.RELEASE_ALERT_ARTISTS", null) ?: "[]")
        if (artists.length() > 0 && !artists.getJSONObject(0).has("id")) {
            found += fresh(artists, since, today)
        } else for (i in 0 until artists.length()) {
            val artist = artists.getJSONObject(i)
            val albums = get("https://api.deezer.com/artist/${artist.getLong("id")}/albums?limit=10")
                .optJSONArray("data") ?: JSONArray()
            for (j in 0 until albums.length()) {
                val album = albums.getJSONObject(j)
                val date = album.optString("release_date")
                val title = album.optString("title")
                if (date > since && date <= today && !version.containsMatchIn(title)) {
                    found += Found(album.optLong("id").toString(), artist.getString("name"), title,
                        album.optString("record_type"))
                }
            }
            Thread.sleep(200)
        }
        val watched = try {
            JSONArray(prefs.getString("flutter.RELEASES_WATCH", null) ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
        for (i in 0 until watched.length()) {
            val w = watched.getJSONObject(i)
            val date = w.optString("date")
            if (date > since && date <= today && found.none { it.id == w.optString("id") }) {
                found += Found(w.optString("id"), w.optString("artist"), w.optString("title"), "")
            }
        }
        val notified = JSONArray(prefs.getString("flutter.RELEASES_NOTIFIED", null) ?: "[]")
        val told = (0 until notified.length()).map { notified.getString(it) }.toMutableList()
        val fresh = found.filter { it.id !in told }.distinctBy { it.id }
        if (fresh.isNotEmpty()) notify(context, prefs, fresh)
        told += fresh.map { it.id }
        prefs.edit()
            .putString("flutter.RELEASES_NOTIFIED", JSONArray(told.takeLast(KEEP_NOTIFIED)).toString())
            .putString("flutter.RELEASES_ALERTED", today)
            .apply()
    }

    /** The artists' releases out after since up to today, from ListenBrainz's list of the last DAYS_BACK days */
    private fun fresh(artists: JSONArray, since: String, today: String): List<Found> {
        val byId = mutableMapOf<String, String>()
        val byName = mutableMapOf<String, String>()
        for (i in 0 until artists.length()) {
            val artist = artists.getJSONObject(i)
            val name = artist.getString("name")
            if (artist.has("mbid")) byId[artist.getString("mbid")] = name else byName[fold(name)] = name
        }
        val releases = get("https://api.listenbrainz.org/1/explore/fresh-releases/?days=$DAYS_BACK&future=false")
            .optJSONObject("payload")?.optJSONArray("releases") ?: JSONArray()
        val found = mutableListOf<Found>()
        for (j in 0 until releases.length()) {
            val release = releases.getJSONObject(j)
            val date = release.optString("release_date").take(10)
            val title = release.optString("release_name")
            val kind = kinds[release.optString("release_group_primary_type")] ?: continue
            if (date <= since || date > today || version.containsMatchIn(title)) continue
            val main = release.optJSONArray("artist_mbids")?.optString(0)
            val first = firstCredit(release.optString("artist_credit_name"))
            // "Bring Me the Horizon & Sega Bodega" is Bring Me the Horizon's, "Simon & Garfunkel" still its own
            val artist = (if (main != null) byId[main] else null)
                ?: byName[fold(first)]
                ?: byName[fold(first.split(joined).first())]
                ?: continue
            found += Found(release.optString("release_group_mbid"), artist, title, kind)
        }
        return found
    }

    private fun get(address: String): JSONObject {
        val connection = URL(address).openConnection() as HttpURLConnection
        connection.connectTimeout = 15_000
        connection.readTimeout = 20_000
        try {
            return JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
        } finally {
            connection.disconnect()
        }
    }

    private fun notify(context: Context, prefs: SharedPreferences, found: List<Found>) {
        val language = prefs.getString("flutter.LANGUAGE", null) ?: Locale.getDefault().language
        val turkish = language == "tr"
        val text = if (found.size == 1) {
            val release = found[0]
            val kind = when (release.kind) {
                "album" -> if (turkish) "albüm" else "album"
                "ep" -> "EP"
                "single" -> "single"
                else -> if (turkish) "şarkı" else "release"
            }
            if (turkish) "${release.artist} yeni bir $kind çıkardı: ${release.title}"
            else "${release.artist} put out a new $kind: ${release.title}"
        } else {
            val names = found.map { it.artist }.distinct().joinToString(", ")
            if (turkish) "Sanatçılarından ${found.size} yeni çıkış var: $names"
            else "${found.size} new releases from your artists: $names"
        }
        val title = if (turkish) "Yeni çıkış" else "New release"

        val notifications = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(
                    CHANNEL, if (turkish) "Yeni çıkışlar" else "New releases", NotificationManager.IMPORTANCE_DEFAULT
                )
            )
        }
        val open = PendingIntent.getActivity(
            context, ID,
            Intent(context, MainActivity::class.java).putExtra(EXTRA, true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(context, CHANNEL)
        else @Suppress("DEPRECATION") Notification.Builder(context)
        notifications.notify(
            ID,
            builder.setSmallIcon(R.drawable.ic_notification)
                .setColor(0xFF1AA34A.toInt())
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
        )
    }
}
