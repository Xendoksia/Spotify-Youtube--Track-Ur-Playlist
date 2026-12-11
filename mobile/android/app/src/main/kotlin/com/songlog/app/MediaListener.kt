package com.songlog.app

import android.content.ComponentName
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * With notification access granted to it, Android lets the app read the phone's media sessions (what Spotify
 * plays, see NowPlaying) and keeps this service running while the app is closed, so it records the plays.
 *
 * The recorder starts with the service, which is all reading the sessions needs. A music app's notification, posted
 * when it starts playing and changed with each song, has the recorder look at the sessions again: Honor holds back
 * the new session event in the background, so Apple Music opened while the app was closed went unrecorded.
 */
class MediaListener : NotificationListenerService() {
    companion object {
        /** Running in this process (ListenerKeeper binds it again when it is not) */
        @Volatile
        var running = false
    }

    private var recorder: PlayRecorder? = null

    override fun onCreate() {
        super.onCreate()
        running = true
        ListenerKeeper.schedule(this)
        recorder = PlayRecorder(this, ComponentName(this, MediaListener::class.java)).also { it.start() }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn?.packageName in MusicApps.packages) PlayRecorder.poke()
    }

    override fun onDestroy() {
        running = false
        recorder?.stop()
        recorder = null
        super.onDestroy()
    }
}
