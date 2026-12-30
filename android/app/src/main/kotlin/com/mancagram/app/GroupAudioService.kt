package com.mancagram.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

class GroupAudioService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    @Suppress("DEPRECATION")
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val mic = intent?.getBooleanExtra("mic", false) == true
        val channel = "manc-voice-chat"
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(NotificationChannel(
                channel, "Sprachchat", NotificationManager.IMPORTANCE_LOW
            ).apply { setShowBadge(false) })
            Notification.Builder(this, channel)
        } else Notification.Builder(this)
        val note = builder.setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle("mancAgram · Sprachchat")
            .setContentText(if (mic) "Mikrofon aktiv" else "Nur zuhören")
            .setOngoing(true).setOnlyAlertOnce(true).build()
        try {
            if (Build.VERSION.SDK_INT >= 30) {
                val kind = ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK or
                    (if (mic) ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE else 0)
                startForeground(56801, note, kind)
            } else startForeground(56801, note)
        } catch (_: SecurityException) { stopSelf() }
        return START_NOT_STICKY
    }
}
