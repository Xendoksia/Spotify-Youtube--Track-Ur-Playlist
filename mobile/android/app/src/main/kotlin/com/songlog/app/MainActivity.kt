package com.songlog.app

import android.Manifest
import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var wrapped: MethodChannel? = null

    /** The month of the summary notification the app was opened from, until Flutter takes it */
    private var tapped: String? = null

    /** Whether the app was opened from a new release's notification (ReleaseNotice), until Flutter takes it */
    private var feed = false

    /** Whether the app was opened from a friend's notification (SocialNotice), until Flutter takes it */
    private var friends = false

    /** Whether the app was opened from the week in review's notification (WeekNotice), until Flutter takes it */
    private var discover = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Not again when the app is opened from the recent apps with the notification's intent
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) {
            tapped = intent.getStringExtra(WrappedNotice.EXTRA)
            feed = intent.getBooleanExtra(ReleaseNotice.EXTRA, false)
            friends = intent.getBooleanExtra(SocialNotice.EXTRA, false)
            discover = intent.getBooleanExtra(WeekNotice.EXTRA, false)
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        PlaySender.screens++
        NowPlaying(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        wrapped = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "playlist_tracker/wrapped").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeTapped" -> {
                        result.success(tapped)
                        tapped = null
                    }
                    "takeFeed" -> {
                        result.success(feed)
                        feed = false
                    }
                    "takeFriends" -> {
                        result.success(friends)
                        friends = false
                    }
                    "takeDiscover" -> {
                        result.success(discover)
                        discover = false
                    }
                    "notifyFriend" -> {
                        SocialNotice.notify(
                            context, call.argument<String>("title") ?: "", call.argument<String>("text") ?: "",
                            call.argument<String>("channel") ?: ""
                        )
                        result.success(null)
                    }
                    "notifyMessage" -> {
                        SocialNotice.notify(
                            context, call.argument<String>("title") ?: "", call.argument<String>("text") ?: "",
                            call.argument<String>("channel") ?: "", friends = false
                        )
                        result.success(null)
                    }
                    // For the summary notification; Android asks only while the user has not said no for good
                    "askPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !WrappedNotice.allowed(context)) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
                        }
                        result.success(null)
                    }
                    "cancel" -> {
                        WrappedNotice.cancel(context, call.arguments as String)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        PlaySender.screens--
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** The notification tapped while the app was open */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.getBooleanExtra(ReleaseNotice.EXTRA, false)) wrapped?.invokeMethod("feed", null)
        if (intent.getBooleanExtra(SocialNotice.EXTRA, false)) wrapped?.invokeMethod("friends", null)
        if (intent.getBooleanExtra(WeekNotice.EXTRA, false)) wrapped?.invokeMethod("discover", null)
        val month = intent.getStringExtra(WrappedNotice.EXTRA) ?: return
        wrapped?.invokeMethod("tapped", month)
    }
}
