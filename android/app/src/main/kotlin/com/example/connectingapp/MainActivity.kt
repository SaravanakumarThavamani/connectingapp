
package com.saravanan.callapp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Notification channels for calls, messages and requests
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

            val manager =
                getSystemService(NotificationManager::class.java)

            // General notification channel
            val channel = NotificationChannel(
                "cc_alerts",
                "Calls, messages and friend requests",
                NotificationManager.IMPORTANCE_HIGH
            )

            channel.description =
                "Incoming calls, new messages and friend requests"

            manager.createNotificationChannel(channel)

            // Incoming call notification channel
            val ring = NotificationChannel(
                "cc_calls",
                "Incoming calls",
                NotificationManager.IMPORTANCE_HIGH
            )

            ring.description = "Rings when someone calls you"

            ring.lockscreenVisibility =
                Notification.VISIBILITY_PUBLIC

            ring.enableVibration(true)

            ring.vibrationPattern =
                longArrayOf(0, 800, 600, 800, 600, 800)

            // Incoming call ringtone configuration
            ring.setSound(
                RingtoneManager.getDefaultUri(
                    RingtoneManager.TYPE_RINGTONE
                ),
                AudioAttributes.Builder()
                    .setUsage(
                        AudioAttributes.USAGE_NOTIFICATION_RINGTONE
                    )
                    .setContentType(
                        AudioAttributes.CONTENT_TYPE_SONIFICATION
                    )
                    .build()
            )

            manager.createNotificationChannel(ring)
        }
    }
}
