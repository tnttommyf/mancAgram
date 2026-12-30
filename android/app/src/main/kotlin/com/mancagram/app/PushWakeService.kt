package com.mancagram.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationManagerCompat
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

// Data-only messages wake the same engine used by MainActivity. No second
// TDLib client or independent copy of the account database is opened.
class PushWakeService : FirebaseMessagingService() {
    companion object {
        private const val name = "com.mancagram.app/wake"
        private val main = Handler(Looper.getMainLooper())

        private var pending: Map<String,String>? = null
        private var listening = false

        fun open(intent: android.content.Intent?, engine: FlutterEngine?) {
            val source = intent ?: return
            val route = source.getStringExtra("manc_route") ?: return
            val chat = source.getStringExtra("manc_chat") ?: return
            val mid = source.getStringExtra("manc_mid") ?: return
            source.removeExtra("manc_route")
            val values = mapOf("manc_route" to route, "manc_chat" to chat, "manc_mid" to mid)
            if (engine == null || !listening) pending = values
            else MethodChannel(engine.dartExecutor.binaryMessenger,name).invokeMethod("tap",values)
        }

        fun bind(context: Context, engine: FlutterEngine) {
            val app = context.applicationContext
            if (android.os.Build.VERSION.SDK_INT >= 26) {
                val manager = app.getSystemService(android.app.NotificationManager::class.java)
                for (audio in 0..1) for (buzz in 0..1) {
                    val id = "manc-noicon-$audio$buzz"
                    manager.createNotificationChannel(android.app.NotificationChannel(
                        id, "Chats", android.app.NotificationManager.IMPORTANCE_HIGH
                    ).apply {
                        if (audio == 0) setSound(null,null)
                        enableVibration(buzz == 1)
                        manager.getNotificationChannel(id.replaceFirst("manc-noicon-", "manc-push-"))?.let { old ->
                            importance = old.importance
                            setSound(old.sound, old.audioAttributes)
                            vibrationPattern = old.vibrationPattern
                            enableVibration(old.shouldVibrate())
                        }
                        setShowBadge(false)
                    })
                }
            }
            MethodChannel(engine.dartExecutor.binaryMessenger, name).setMethodCallHandler { call, result ->
                if (call.method == "channels") {
                    if (android.os.Build.VERSION.SDK_INT >= 26) {
                        val manager = app.getSystemService(android.app.NotificationManager::class.java)
                        for (id in (call.arguments as? List<*>)?.filterIsInstance<String>().orEmpty()) {
                            val parts = Regex("manc-noicon-([01])([01])(?:-(bell|chime|crystal|drop|echo|orbit|pearl|pulse|ring|velvet|wood|opal|silk|dew|bamboo|hush|sonar|lumen|ripple|halo|bloom|radar|comet|prism|nova|pixel|spark|beacon|quartz|vector|flare))?(-double)?").matchEntire(id)?.groupValues ?: continue
                            manager.createNotificationChannel(android.app.NotificationChannel(
                                id, "Chats", android.app.NotificationManager.IMPORTANCE_HIGH
                            ).apply {
                                if (parts[1] == "0") setSound(null, null)
                                else if (parts[3].isNotEmpty()) setSound(
                                    android.net.Uri.parse("android.resource://${app.packageName}/raw/${parts[3]}"),
                                    android.media.AudioAttributes.Builder().setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION).build())
                                if (parts[4].isNotEmpty()) vibrationPattern = longArrayOf(0,240,100,300)
                                enableVibration(parts[2] == "1")
                                manager.getNotificationChannel(id.replaceFirst("manc-noicon-", "manc-push-"))?.let { old ->
                                    importance = old.importance
                                    setSound(old.sound, old.audioAttributes)
                                    vibrationPattern = old.vibrationPattern
                                    enableVibration(old.shouldVibrate())
                                }
                                setShowBadge(false)
                            })
                        }
                    }
                    result.success(null)
                    return@setMethodCallHandler
                }
                if (call.method == "initial") {
                    listening = true
                    result.success(pending)
                    pending = null
                    return@setMethodCallHandler
                }
                if (call.method != "token") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    if (!NotificationManagerCompat.from(app).areNotificationsEnabled()) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    val config = call.arguments as Map<*, *>
                    val f = FirebaseApp.getInstance().options
                    require(f.applicationId == config["app"] && f.projectId == config["project"] &&
                        f.gcmSenderId == config["sender"] && f.apiKey == config["api"])
                    FirebaseMessaging.getInstance().token.addOnCompleteListener {
                        if (it.isSuccessful) result.success(it.result)
                        else result.error("fcm","Token unavailable",null)
                    }
                } catch (_: Exception) {
                    result.error("fcm", "Configuration unavailable", null)
                }
            }
        }
    }

    override fun onNewToken(token: String) {
        main.post {
            val engine = FlutterEngineCache.getInstance().get(AudioServicePlugin.getFlutterEngineId())
                ?: return@post
            MethodChannel(engine.dartExecutor.binaryMessenger, name).invokeMethod("refresh", null)
        }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val route = message.data["manc_wake"] ?: return
        if (!route.matches(Regex("[a-f0-9]{64}")) ||
            !NotificationManagerCompat.from(this).areNotificationsEnabled()) return
        val proof = message.data["manc_pair"]
        val method = if (proof == null) "wake" else "pair"
        val arguments: Any = if (proof == null) route else message.data
        val done = CountDownLatch(1)
        main.post {
            try {
                val engine = AudioServicePlugin.getFlutterEngine(applicationContext)
                bind(applicationContext, engine)
                val channel = MethodChannel(engine.dartExecutor.binaryMessenger, name)
                val callback = object : MethodChannel.Result {
                    override fun success(result: Any?) { done.countDown() }
                    override fun error(code: String, message: String?, details: Any?) { done.countDown() }
                    override fun notImplemented() {
                        if (done.count > 0) main.postDelayed({
                            if (done.count > 0) channel.invokeMethod(method, arguments, this)
                        }, 250)
                    }
                }
                channel.invokeMethod(method, arguments, callback)
            } catch (_: Exception) { done.countDown() }
        }
        try { done.await(16, TimeUnit.SECONDS) }
        catch (_: InterruptedException) { Thread.currentThread().interrupt() }
        finally { done.countDown() }
    }
}
