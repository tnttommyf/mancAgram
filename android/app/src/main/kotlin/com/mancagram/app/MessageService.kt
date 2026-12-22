package com.mancagram.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat

// User-initiated, visible keep-alive for the existing TDLib client. Never restart after termination.
class MessageService : Service() {
    override fun onBind(intent: Intent?) = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val id = "connection-no-badge"
        if (Build.VERSION.SDK_INT >= 26) {
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(NotificationChannel(id, "Telegram", NotificationManager.IMPORTANCE_LOW).apply { setShowBadge(false) })
        }
        val text = if (java.util.Locale.getDefault().language == "de") "Nachrichtenempfang aktiv" else "Message reception active"
        val notification = NotificationCompat.Builder(this,id)
            .setContentTitle("mancAgram").setContentText(text).setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true).setSilent(true).build()
        startForeground(827,notification)
        return START_NOT_STICKY
    }
}
