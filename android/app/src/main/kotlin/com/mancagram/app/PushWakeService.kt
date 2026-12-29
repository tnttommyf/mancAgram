package com.mancagram.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationManagerCompat
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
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

        fun bind(context: Context, engine: FlutterEngine) {
            val app = context.applicationContext
            MethodChannel(engine.dartExecutor.binaryMessenger, name).setMethodCallHandler { call, result ->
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
                    val f = configure(app, config)
                    app.getSharedPreferences("push-client", Context.MODE_PRIVATE).edit().apply {
                        for (key in listOf("project","app","sender","api")) putString(key, config[key] as String)
                    }.apply()
                    FirebaseMessaging.getInstance().token.addOnCompleteListener {
                        if (it.isSuccessful && FirebaseApp.getInstance() == f) result.success(it.result)
                        else result.error("fcm", "Token unavailable", null)
                    }
                } catch (_: Exception) {
                    result.error("fcm", "Configuration unavailable", null)
                }
            }
        }

        private fun configure(context: Context, config: Map<*, *>): FirebaseApp {
            val options = FirebaseOptions.Builder()
                .setApplicationId(config["app"] as String)
                .setProjectId(config["project"] as String)
                .setGcmSenderId(config["sender"] as String)
                .setApiKey(config["api"] as String).build()
            val app = runCatching { FirebaseApp.getInstance() }.getOrNull()
                ?: FirebaseApp.initializeApp(context, options)
            require(app.options.applicationId == options.applicationId &&
                app.options.projectId == options.projectId)
            return app
        }
    }

    override fun onCreate() {
        super.onCreate()
        val config = getSharedPreferences("push-client", MODE_PRIVATE).all
        if (config.isNotEmpty()) runCatching { configure(applicationContext, config) }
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
                            if (done.count > 0) channel.invokeMethod("wake", route, this)
                        }, 250)
                    }
                }
                channel.invokeMethod("wake", route, callback)
            } catch (_: Exception) { done.countDown() }
        }
        try { done.await(16, TimeUnit.SECONDS) }
        catch (_: InterruptedException) { Thread.currentThread().interrupt() }
        finally { done.countDown() }
    }
}
