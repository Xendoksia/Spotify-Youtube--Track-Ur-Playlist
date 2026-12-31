package com.songlog.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * "Ece wants to add you as a friend": what is new with friends (a request, a request accepted, a reaction), told by
 * Flutter (data/friends.dart notices) while the app runs. Tapping it opens the app on Friends.
 */
object SocialNotice {
    /** In the intent of a tapped notification */
    const val EXTRA = "open_friends"

    private const val CHANNEL = "friends"
    private const val MESSAGES = "messages"
    private const val FIRST_ID = 100
    private const val IDS = 20

    /** Each notice gets its own id in turn, so a few in a row all show */
    private var next = 0

    /** A message from Songlog (the admin panel's, data/messages.dart) goes the same way in a channel of its own and
     * opens the app where it was, not Friends */
    fun notify(context: Context, title: String, text: String, channelName: String, friends: Boolean = true) {
        if (!WrappedNotice.allowed(context)) return
        val notifications = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(if (friends) CHANNEL else MESSAGES, channelName, NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
        val id = FIRST_ID + next
        next = (next + 1) % IDS
        val open = PendingIntent.getActivity(
            context, id,
            Intent(context, MainActivity::class.java).putExtra(EXTRA, friends)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(context, if (friends) CHANNEL else MESSAGES)
        else @Suppress("DEPRECATION") Notification.Builder(context)
        notifications.notify(
            id,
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
