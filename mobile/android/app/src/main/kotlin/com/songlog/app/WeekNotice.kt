package com.songlog.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * "Your week in review is ready: 312 plays, most of all Linkin Park": on Mondays from 10:00, one notification for
 * the week before, as the desktop app's music/week_notice.py. Checked by ListenerKeeper's job every 15 minutes;
 * tapping it opens the app on Discover, where the week's note stands on top.
 *
 * What it reads Flutter keeps in its shared preferences (data/week_note.dart): WEEK_NOTE (the Monday, the week's
 * plays and its most played artist, written when the app opens on a Monday), LAST_PLAY_DAY (the day of the newest
 * play, for a plain notification when the app was not opened since Monday began) and LANGUAGE. It keeps
 * WEEK_NOTICED (the Monday it was told).
 */
object WeekNotice {
    /** In the intent of a tapped notification */
    const val EXTRA = "open_discover"

    private const val FROM_HOUR = 10
    private const val CHANNEL = "week"
    private const val ID = 6

    fun check(context: Context) {
        val now = Calendar.getInstance()
        if (now.get(Calendar.DAY_OF_WEEK) != Calendar.MONDAY || now.get(Calendar.HOUR_OF_DAY) < FROM_HOUR) return
        if (!WrappedNotice.allowed(context)) return
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val monday = day(now)
        if (prefs.getString("flutter.WEEK_NOTICED", null) == monday) return
        val turkish = (prefs.getString("flutter.LANGUAGE", null) ?: Locale.getDefault().language) == "tr"
        val note = prefs.getString("flutter.WEEK_NOTE", null)?.let {
            try {
                JSONObject(it)
            } catch (_: Exception) {
                null
            }
        }
        val text = if (note != null && note.optString("week") == monday) {
            val plays = note.optInt("plays")
            if (plays <= 0) return
            val artist = note.optString("artist")
            when {
                artist.isEmpty() && turkish -> "Haftanın karnesi hazır: $plays dinleme."
                artist.isEmpty() -> "Your week in review is ready: $plays plays."
                turkish -> "Haftanın karnesi hazır: $plays dinleme, en çok $artist."
                else -> "Your week in review is ready: $plays plays, most of all $artist."
            }
        } else {
            // The app was not opened since Monday began: told without numbers, when the week before had plays
            val weekBefore = day(Calendar.getInstance().apply { add(Calendar.DAY_OF_MONTH, -7) })
            val last = prefs.getString("flutter.LAST_PLAY_DAY", null) ?: return
            if (last < weekBefore) return
            if (turkish) "Haftanın karnesi hazır. Geçen hafta neler dinlediğine bir bak."
            else "Your week in review is ready. See what you played last week."
        }
        notify(context, text, turkish)
        prefs.edit().putString("flutter.WEEK_NOTICED", monday).apply()
    }

    private fun day(moment: Calendar) = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(moment.time)

    private fun notify(context: Context, text: String, turkish: Boolean) {
        val notifications = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(
                    CHANNEL, if (turkish) "Haftalık karne" else "Week in review", NotificationManager.IMPORTANCE_DEFAULT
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
                .setContentTitle("Songlog")
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
        )
    }
}
