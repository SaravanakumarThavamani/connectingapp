package com.saravanan.callapp

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Heads-up channel used by push notifications (calls, messages, requests).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                "cc_alerts",
                "Calls, messages and friend requests",
                NotificationManager.IMPORTANCE_HIGH
            )
            channel.description = "Incoming calls, new messages and friend requests"
            manager.createNotificationChannel(channel)
        }
    }
}
