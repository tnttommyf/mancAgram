package com.mancagram.app

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import kotlin.concurrent.thread

class MainActivity : AudioServiceFragmentActivity() {
    private var storyViews = 0
    private var secureBeforeStory = false
    private var accessReply: MethodChannel.Result? = null
    private val decisions by lazy { getSharedPreferences("permissionDecisions", MODE_PRIVATE) }
    private var settingsReply: MethodChannel.Result? = null
    private fun rememberDecisions(grants: Map<String,Boolean>) {
        val batch = decisions.edit()
        for ((key, granted) in grants) batch.putBoolean(key, !granted)
        batch.apply()
    }
    private val requestSettings = registerForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.RequestMultiplePermissions()
    ) { grants ->
        rememberDecisions(grants)
        settingsReply?.success(true)
        settingsReply = null
    }
    private fun permissionGroups(): Map<String, List<String>> {
        val sdk = android.os.Build.VERSION.SDK_INT
        return linkedMapOf(
            "Fotos und Videos" to when {
                sdk >= 34 -> listOf("READ_MEDIA_IMAGES","READ_MEDIA_VIDEO","READ_MEDIA_VISUAL_USER_SELECTED")
                sdk >= 33 -> listOf("READ_MEDIA_IMAGES","READ_MEDIA_VIDEO")
                else -> listOf("READ_EXTERNAL_STORAGE")
            },
            "Mikrofon" to listOf("RECORD_AUDIO"),
            "Kamera" to listOf("CAMERA"),
            "Benachrichtigungen" to if (sdk >= 33) listOf("POST_NOTIFICATIONS") else emptyList()
        ).mapValues { entry -> entry.value.map { "android.permission.$it" } }
    }
    private fun permissionState(key:String, names:List<String>):String {
        fun granted(name:String) = androidx.core.content.ContextCompat.checkSelfPermission(this,name) == android.content.pm.PackageManager.PERMISSION_GRANTED
        val required = names.filterNot { it.endsWith("VISUAL_USER_SELECTED") }
        if (required.all { granted(it) }) {
            if (key == "Benachrichtigungen" && !androidx.core.app.NotificationManagerCompat.from(this).areNotificationsEnabled()) return "Verweigert"
            return "Erlaubt"
        }
        if (names.any { granted(it) }) return "Eingeschränkter Zugriff"
        return if (required.any { decisions.getBoolean(it,false) || androidx.core.app.ActivityCompat.shouldShowRequestPermissionRationale(this,it) }) "Verweigert" else "Nicht erteilt"
    }
    private fun openPermissions(key:String?):Boolean {
        if (key == "Benachrichtigungen" && android.os.Build.VERSION.SDK_INT >= 26) {
            try {
                startActivity(android.content.Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName))
                return true
            } catch (_:Exception) { /* Fall back to the app detail page. */ }
        }
        return runCatching {
            startActivity(android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,android.net.Uri.parse("package:"+packageName)))
        }.isSuccess
    }
    private val requestPhotos = registerForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.RequestMultiplePermissions()
    ) { grants ->
        rememberDecisions(grants)
        accessReply?.success(grants.values.any { it })
        accessReply = null
    }
    private val images = java.util.concurrent.Executors.newFixedThreadPool(2)
    private fun photos(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        if (call.method == "access") {
            val permissions = when {
                android.os.Build.VERSION.SDK_INT >= 34 -> arrayOf("android.permission.READ_MEDIA_IMAGES","android.permission.READ_MEDIA_VIDEO","android.permission.READ_MEDIA_VISUAL_USER_SELECTED")
                android.os.Build.VERSION.SDK_INT >= 33 -> arrayOf("android.permission.READ_MEDIA_IMAGES","android.permission.READ_MEDIA_VIDEO")
                else -> arrayOf("android.permission.READ_EXTERNAL_STORAGE")
            }
            if (permissions.all { checkSelfPermission(it) == android.content.pm.PackageManager.PERMISSION_GRANTED } ||
                (android.os.Build.VERSION.SDK_INT >= 34 && checkSelfPermission("android.permission.READ_MEDIA_VISUAL_USER_SELECTED") == android.content.pm.PackageManager.PERMISSION_GRANTED)) result.success(true)
            else if (accessReply == null) { accessReply = result; requestPhotos.launch(permissions) }
            else result.success(false)
            return
        }
        if (call.method == "settings") {
            startActivity(android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:$packageName")))
            result.success(null)
            return
        }
        images.execute {
            val data = runCatching {
                val media = android.provider.MediaStore.Files.getContentUri("external")
                when (call.method) {
                    "page", "albums" -> {
                        val buckets = linkedMapOf("" to "Galerie")
                        val filter = when {
                            call.argument<Boolean>("videos") != true -> "media_type=1"
                            call.argument<Boolean>("images") == false -> "media_type=3"
                            else -> "media_type IN (1,3)"
                        }
                        val rows = mutableListOf<Map<String,Any>>()
                        val id = call.argument<String>("id") ?: ""
                        val offset = call.argument<Int>("offset") ?: 0
                        contentResolver.query(media, arrayOf("_id","_size","bucket_id","bucket_display_name","media_type"),
                            if (id.isEmpty()) filter else "$filter AND bucket_id=?",
                            if (id.isEmpty()) null else arrayOf(id), "date_added DESC,_id DESC")?.use { cursor ->
                            if (call.method == "albums") {
                                while (cursor.moveToNext()) {
                                    val label = cursor.getString(3) ?: continue
                                    val key = cursor.getString(2) ?: continue
                                    buckets[key] = label
                                }
                            } else {
                                cursor.moveToPosition(offset - 1)
                                while (rows.size < 60 && cursor.moveToNext()) {
                                    val prefix = if (cursor.getInt(4)==3) "video:" else ""
                                    rows.add(mapOf("id" to (prefix+cursor.getLong(0).toString()),"size" to cursor.getLong(1)))
                                }
                            }
                        }
                        if (call.method == "albums") buckets.map { mapOf("id" to it.key,"name" to it.value) } else rows
                    }
                    else -> {
                        val arg = call.arguments as String
                        val video = arg.startsWith("video:")
                        val id = arg.removePrefix("video:").toLong()
                        val collection = if (video) android.provider.MediaStore.Video.Media.EXTERNAL_CONTENT_URI else android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                        val uri = android.content.ContentUris.withAppendedId(collection,id)
                        if (call.method == "thumb") {
                            val bitmap = if (android.os.Build.VERSION.SDK_INT >= 29)
                                contentResolver.loadThumbnail(uri,android.util.Size(350,350),null)
                            else if (video) android.provider.MediaStore.Video.Thumbnails.getThumbnail(contentResolver,id,android.provider.MediaStore.Video.Thumbnails.MINI_KIND,null)
                            else android.provider.MediaStore.Images.Thumbnails.getThumbnail(contentResolver,id,android.provider.MediaStore.Images.Thumbnails.MINI_KIND,null)
                            java.io.ByteArrayOutputStream().use { out ->
                                try { requireNotNull(bitmap).compress(android.graphics.Bitmap.CompressFormat.JPEG,87,out) } finally { bitmap?.recycle() }
                                out.toByteArray()
                            }
                        } else if(video && call.method=="movie") {
                            val temp = java.io.File.createTempFile("attachment", ".mp4",cacheDir)
                            try {
                                requireNotNull(contentResolver.openInputStream(uri)).use { input -> temp.outputStream().use { input.copyTo(it) } }
                                temp.absolutePath
                            } catch(e: Exception){ temp.delete(); throw e }
                        } else contentResolver.openInputStream(uri)?.use { input ->
                            // MethodChannel also allocates a serialized copy. Bound peak heap use even for unknown lengths.
                            val limit = minOf(48L shl 20, Runtime.getRuntime().maxMemory() / 8)
                            val buffer = ByteArray(65536)
                            java.io.ByteArrayOutputStream().use { out ->
                                while (true) {
                                    val n = input.read(buffer)
                                    if (n < 0) break
                                    require(out.size() + n <= limit) { "Image exceeds available memory budget" }
                                    out.write(buffer,0,n)
                                }
                                out.toByteArray()
                            }
                        }
                    }
                }
            }
            runOnUiThread {
                if (data.isFailure) result.error("photos","Photo unavailable",null)
                else result.success(data.getOrNull())
            }
        }
    }
    private val earSensor by lazy { getSystemService(android.hardware.SensorManager::class.java) }
    private var screen: android.os.PowerManager.WakeLock? = null
    private var audioState: Pair<Int,Boolean>? = null
    private val earListener = object : android.hardware.SensorEventListener {
        override fun onAccuracyChanged(sensor: android.hardware.Sensor?, accuracy: Int) {}
        override fun onSensorChanged(e: android.hardware.SensorEvent) {
            routeEar(e.values[0] < minOf(5f, e.sensor.maximumRange))
        }
    }

    @Suppress("DEPRECATION")
    private fun routeEar(near: Boolean) {
        val audio = getSystemService(android.media.AudioManager::class.java) ?: return
        if (!near) {
            screen?.let { if (it.isHeld) it.release() }
            screen = null
            val previous = audioState ?: return
            audioState = null
            if (audio.mode == android.media.AudioManager.MODE_IN_COMMUNICATION) {
                if (android.os.Build.VERSION.SDK_INT >= 31) audio.clearCommunicationDevice()
                else audio.isSpeakerphoneOn = previous.second
                audio.mode = previous.first
            }
            return
        }
        if (audioState != null || audio.mode != android.media.AudioManager.MODE_NORMAL ||
            audio.isWiredHeadsetOn || audio.isBluetoothA2dpOn || audio.isBluetoothScoOn) return
        val power = getSystemService(android.os.PowerManager::class.java) ?: return
        if (!power.isWakeLockLevelSupported(android.os.PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK)) return
        try {
            audioState = Pair(audio.mode, audio.isSpeakerphoneOn)
            audio.mode = android.media.AudioManager.MODE_IN_COMMUNICATION
            if (android.os.Build.VERSION.SDK_INT >= 31) {
                val receiver = audio.availableCommunicationDevices.firstOrNull {
                    it.type == android.media.AudioDeviceInfo.TYPE_BUILTIN_EARPIECE
                }
                if (receiver == null || !audio.setCommunicationDevice(receiver)) { routeEar(false); return }
            } else audio.isSpeakerphoneOn = false
            screen = power.newWakeLock(android.os.PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK, "mancAgram:voice")
            screen?.acquire(30 * 60 * 1000L)
        } catch (_: Exception) { routeEar(false) }
    }

    private fun listenEar(on: Boolean) {
        val sensors = earSensor ?: return
        sensors.unregisterListener(earListener)
        if (!on) { routeEar(false); return }
        val sensor = sensors.getDefaultSensor(android.hardware.Sensor.TYPE_PROXIMITY) ?: return
        sensors.registerListener(earListener, sensor, android.hardware.SensorManager.SENSOR_DELAY_NORMAL)
    }

    private var voiceBluetooth: MethodChannel.Result? = null
    private val requestVoiceBluetooth = registerForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.RequestPermission()
    ) { granted ->
        voiceBluetooth?.success(granted)
        voiceBluetooth = null
    }
    private var unlockSignal: android.os.CancellationSignal? = null

    @android.annotation.TargetApi(30)
    private fun strongUnlock(result: MethodChannel.Result) {
        if (unlockSignal != null) { result.success(false); return }
        val signal = android.os.CancellationSignal()
        unlockSignal = signal
        fun finishUnlock(ok: Boolean) {
            if (unlockSignal === signal) {
                unlockSignal = null
                result.success(ok)
            }
        }
        try {
            val prompt = android.hardware.biometrics.BiometricPrompt.Builder(this)
                .setTitle("mancAgram entsperren")
                .setAllowedAuthenticators(android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_STRONG)
                .setNegativeButton(getString(android.R.string.cancel), mainExecutor) { _,_ -> finishUnlock(false) }
                .build()
            prompt.authenticate(signal, mainExecutor, object : android.hardware.biometrics.BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(auth: android.hardware.biometrics.BiometricPrompt.AuthenticationResult) { finishUnlock(true) }
                override fun onAuthenticationError(code: Int, message: CharSequence) { finishUnlock(false) }
            })
        } catch (_: Exception) { finishUnlock(false) }
    }

    // MediaPlayer never requests audio focus on its own. Only silent MP4 animations
    // use this channel, independently of the audio service and normal video players.
    private val silentLoops = mutableMapOf<Long, Pair<android.media.MediaPlayer, io.flutter.view.TextureRegistry.SurfaceTextureEntry>>()
    private fun releaseLoop(id: Long) {
        val (player, entry) = silentLoops.remove(id) ?: return
        player.release()
        entry.release()
    }
    private fun registerLoops(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger,"com.mancagram.app/silent-gif").setMethodCallHandler { call,result ->
            if (call.method != "open") {
                val id = (call.arguments as Number).toLong()
                val player = silentLoops[id]?.first
                try {
                    when (call.method) {
                        "close" -> releaseLoop(id)
                        "pause" -> if (player?.isPlaying == true) player.pause()
                        "play" -> player?.start()
                        else -> return@setMethodCallHandler result.notImplemented()
                    }
                    result.success(null)
                } catch (_: Exception) { result.error("gif", "Playback failed", null) }
                return@setMethodCallHandler
            }
            val path = call.arguments as? String
            if (path == null || !File(path).isFile) {
                result.error("gif","Missing local animation",null)
                return@setMethodCallHandler
            }
            val entry = engine.renderer.createSurfaceTexture()
            val id = entry.id()
            val player = android.media.MediaPlayer()
            silentLoops[id] = Pair(player,entry)
            var waiting = true
            fun failed() {
                if (waiting) {
                    waiting = false
                    releaseLoop(id)
                    result.error("gif", "Cannot decode animation", null)
                }
            }
            try {
                val surface = android.view.Surface(entry.surfaceTexture())
                try { player.setSurface(surface) } finally { surface.release() }
                player.setDataSource(path)
                player.setOnErrorListener { _, _, _ -> failed(); true }
                player.setOnPreparedListener {
                    if (waiting && silentLoops.containsKey(id)) {
                        try {
                            it.setVolume(0f,0f)
                            it.isLooping = true
                            val w = it.videoWidth
                            val h = it.videoHeight
                            if (w <= 0 || h <= 0) failed() else {
                                entry.surfaceTexture().setDefaultBufferSize(w,h)
                                waiting = false
                                result.success(listOf(id,w,h))
                            }
                        } catch (_: Exception) { failed() }
                    }
                }
                player.prepareAsync()
                android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({ failed() },6500)
            } catch (_: Exception) { failed() }
        }
    }
    override fun onDestroy() {
        silentLoops.keys.toList().forEach { releaseLoop(it) }
        unlockSignal?.cancel()
        listenEar(false)
        images.shutdownNow()
        super.onDestroy()
    }
    private var sample: android.media.MediaPlayer? = null
    private fun stopSample() {
        val old = sample
        sample = null
        old?.release()
    }
    private fun protectWindow() {
        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
        if (android.os.Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(false)
    }
    override fun onResume() {
        super.onResume()
        if (storyViews > 0) protectWindow()
    }
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus && storyViews > 0) protectWindow()
    }
    override fun onPause() {
        stopSample()
        super.onPause()
    }
    private var exportRequest: Pair<File, MethodChannel.Result>? = null
    private val destination = registerForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.StartActivityForResult()
    ) { response ->
        val request = exportRequest ?: return@registerForActivityResult
        exportRequest = null
        val uri = response.data?.data
        if (response.resultCode != RESULT_OK || uri == null || uri.scheme != "content") {
            request.second.success(false)
            return@registerForActivityResult
        }
        thread {
            val copied = runCatching {
                requireNotNull(contentResolver.openOutputStream(uri, "wt")).use { out ->
                    request.first.inputStream().use { input -> input.copyTo(out) }
                }
            }
            runOnUiThread {
                if (copied.isFailure) {
                    request.second.error("save", "Save failed", null)
                } else {
                    val view = android.content.Intent(android.content.Intent.ACTION_VIEW)
                        .setDataAndType(uri, runCatching { contentResolver.getType(uri) }.getOrNull() ?: "*/*")
                        .addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    runCatching { startActivity(android.content.Intent.createChooser(view, null)) }
                    request.second.success(true)
                }
            }
        }
    }

    // Keep delivered messages and their PendingIntents. Update existing
    // notification IDs silently, without cancelling unrelated notifications.
    private fun clearLegacyCounts() {
        if (android.os.Build.VERSION.SDK_INT < 26) return
        val manager = getSystemService(android.app.NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        val quiet = "delivered-no-badge"
        for (entry in manager.activeNotifications) {
            val old = entry.notification
            val channel = old.channelId ?: continue
            if (channel == quiet || !entry.isClearable) continue
            if (manager.getNotificationChannel(channel)?.canShowBadge() != true) continue
            if (!(channel.startsWith("manc-push-") || channel.startsWith("msg-") || channel.startsWith("stories-") ||
                  channel.startsWith("join-") || channel.startsWith("boxing"))) continue
            runCatching {
                manager.createNotificationChannel(android.app.NotificationChannel(
                    quiet, "mancAgram", android.app.NotificationManager.IMPORTANCE_LOW
                ).apply { setShowBadge(false); setSound(null, null); enableVibration(false) })
                val updated = android.app.Notification.Builder.recoverBuilder(this, old)
                    .setChannelId(quiet).setOnlyAlertOnce(true).setNumber(0)
                    .setBadgeIconType(android.app.Notification.BADGE_ICON_NONE).build()
                manager.notify(entry.tag, entry.id, updated)
            }
        }
    }

    private val shared by lazy { IncomingShare(this) }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        PushWakeService.open(intent, flutterEngine)
        shared.accept(intent)
    }

    @android.annotation.TargetApi(34)
    private fun loginAssertion(options: String, result: MethodChannel.Result) {
        try {
            val data = android.os.Bundle().apply {
                putString("androidx.credentials.BUNDLE_KEY_SUBTYPE",
                    "androidx.credentials.BUNDLE_VALUE_SUBTYPE_GET_PUBLIC_KEY_CREDENTIAL_OPTION")
                putString("androidx.credentials.BUNDLE_KEY_REQUEST_JSON", options)
            }
            val option = android.credentials.CredentialOption.Builder(
                "androidx.credentials.TYPE_PUBLIC_KEY_CREDENTIAL", data, android.os.Bundle(data)).build()
            val request = android.credentials.GetCredentialRequest.Builder(android.os.Bundle())
                .addCredentialOption(option).build()
            val manager = getSystemService(android.credentials.CredentialManager::class.java)
            if (manager == null) { result.success(null); return }
            manager.getCredential(this, request, null, mainExecutor,
                object : android.os.OutcomeReceiver<android.credentials.GetCredentialResponse, android.credentials.GetCredentialException> {
                    override fun onResult(response: android.credentials.GetCredentialResponse) {
                        result.success(response.credential.data.getString("androidx.credentials.BUNDLE_KEY_AUTHENTICATION_RESPONSE_JSON"))
                    }
                    override fun onError(error: android.credentials.GetCredentialException) { result.success(null) }
                })
        } catch (_: Exception) { result.success(null) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory("com.mancagram.app/secure-thumbnail", SecureThumbnailFactory())
        registerLoops(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"com.mancagram.app/device68").setMethodCallHandler { call,result ->
            when (call.method) {
                "strongBiometrics" -> if (android.os.Build.VERSION.SDK_INT >= 30) strongUnlock(result) else result.success(null)
                "battery" -> result.success(getSystemService(android.os.BatteryManager::class.java)?.getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY))
                "groupBluetooth" -> {
                    val permission = "android.permission.BLUETOOTH_CONNECT"
                    if (android.os.Build.VERSION.SDK_INT < 31 || checkSelfPermission(permission) == android.content.pm.PackageManager.PERMISSION_GRANTED) result.success(true)
                    else if (voiceBluetooth != null) result.success(false)
                    else { voiceBluetooth = result; requestVoiceBluetooth.launch(permission) }
                }
                "group" -> {
                    val service = android.content.Intent(this, GroupAudioService::class.java)
                    try {
                        if (call.arguments == null) stopService(service)
                        else {
                            service.putExtra("mic", call.arguments == true)
                            if (android.os.Build.VERSION.SDK_INT >= 26) startForegroundService(service)
                            else startService(service)
                        }
                        result.success(null)
                    } catch (_: Exception) { result.error("AUDIO_SERVICE", "Sprachchat nicht verfügbar", null) }
                }
                "ear" -> { listenEar(call.arguments == true); result.success(null) }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"com.mancagram.app/login-passkey").setMethodCallHandler { call,result ->
            val options = call.arguments as? String
            if (call.method == "get" && options != null && android.os.Build.VERSION.SDK_INT >= 34) {
                loginAssertion(options, result)
            } else result.success(null)
        }
        PushWakeService.bind(this, flutterEngine)
        PushWakeService.open(intent, flutterEngine)
        shared.bind(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"com.mancagram.app/matte37").setMethodCallHandler { call,result ->
            val bytes = call.arguments as? ByteArray
            if (call.method != "subject" || bytes == null) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            kotlin.concurrent.thread {
                val png = runCatching {
                    val bitmap = android.graphics.BitmapFactory.decodeByteArray(bytes,0,bytes.size) ?: error("decode")
                    val options = com.google.mlkit.vision.segmentation.subject.SubjectSegmenterOptions.Builder().enableForegroundBitmap().build()
                    val client = com.google.mlkit.vision.segmentation.subject.SubjectSegmentation.getClient(options)
                    try {
                        val input = com.google.mlkit.vision.common.InputImage.fromBitmap(bitmap,0)
                        val cut = com.google.android.gms.tasks.Tasks.await(client.process(input),30,java.util.concurrent.TimeUnit.SECONDS)
                        val subject = cut.foregroundBitmap ?: error("subject")
                        java.io.ByteArrayOutputStream().use {
                            check(subject.compress(android.graphics.Bitmap.CompressFormat.PNG,100,it))
                            it.toByteArray()
                        }
                    } finally {
                        client.close()
                    }
                }.getOrNull()
                runOnUiThread { result.success(png) }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"com.mancagram.app/clip35").setMethodCallHandler { call,result ->
            val path=call.argument<String>("path")
            if (call.method == "galleryFrame") {
                if (path == null) { result.success(null); return@setMethodCallHandler }
                images.execute {
                    val bytes = runCatching {
                        val file = File(path).canonicalFile
                        require(file.path.startsWith(File(applicationInfo.dataDir).canonicalPath + File.separator))
                        val reader = android.media.MediaMetadataRetriever()
                        try {
                            reader.setDataSource(file.path)
                            val mode = android.media.MediaMetadataRetriever.OPTION_CLOSEST
                            val frame = if (android.os.Build.VERSION.SDK_INT >= 27)
                                reader.getScaledFrameAtTime(500000L, mode, 420, 420)
                            else reader.getFrameAtTime(500000L, mode)
                            if (frame == null) null else try {
                                java.io.ByteArrayOutputStream().use { out ->
                                    frame.compress(android.graphics.Bitmap.CompressFormat.JPEG, 85, out)
                                    out.toByteArray()
                                }
                            } finally { frame.recycle() }
                        } finally { reader.release() }
                    }.getOrNull()
                    runOnUiThread { result.success(bytes) }
                }
                return@setMethodCallHandler
            }
            val dir=call.argument<String>("directory")
            val count=call.argument<Int>("frames") ?: 0
            val start=call.argument<Int>("start") ?: -1
            if (call.method!="extract" || path==null || dir==null || count !in 10..100 || start<0 || !File(dir).canonicalPath.startsWith(cacheDir.canonicalPath+File.separator)) {
                result.error("INVALID","clip",null)
            } else Thread {
                try {
                    val reader=android.media.MediaMetadataRetriever()
                    try {
                        reader.setDataSource(path)
                        for (i in 0 until count) {
                            val time=(start.toLong()+100*i)*1000L
                            val mode=android.media.MediaMetadataRetriever.OPTION_CLOSEST
                            val bitmap=reader.getFrameAtTime(time,mode) ?: error("No frame")
                            val scale=minOf(1.0,960.0/maxOf(bitmap.width,bitmap.height))
                            val scaled=android.graphics.Bitmap.createScaledBitmap(bitmap,maxOf(1,(bitmap.width*scale).toInt()),maxOf(1,(bitmap.height*scale).toInt()),true)
                            File(dir,"$i.jpg").outputStream().use { out -> check(scaled.compress(android.graphics.Bitmap.CompressFormat.JPEG,93,out)) }
                            if (scaled!==bitmap) scaled.recycle()
                            bitmap.recycle()
                        }
                    } finally { reader.release() }
                    runOnUiThread { result.success(true) }
                } catch (_:Exception){ runOnUiThread { result.error("DECODE","clip",null) } }
            }.start()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"com.mancagram.app/permissions").setMethodCallHandler { call,result ->
            val key = call.arguments as? String
            val groups = permissionGroups()
            when(call.method){
                "status" -> result.success(groups.mapValues { permissionState(it.key,it.value) })
                "open" -> result.success(openPermissions(key))
                "request" -> {
                    val names = key?.let { groups[it] }
                    if (key == null || names == null || settingsReply != null || accessReply != null) {
                        result.success(false)
                    } else if (permissionState(key,names) != "Nicht erteilt" || names.isEmpty()) {
                        result.success(openPermissions(key))
                    } else {
                        settingsReply = result
                        try { requestSettings.launch(names.toTypedArray()) }
                        catch (_:Exception) { settingsReply = null; result.success(false) }
                    }
                }
                else -> result.notImplemented()
            }
        }
        runCatching { clearLegacyCounts() }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mancagram.app/story-protection")
            .setMethodCallHandler { call, result ->
                val flag = android.view.WindowManager.LayoutParams.FLAG_SECURE
                when (call.method) {
                    "enter" -> {
                        if (storyViews == 0) secureBeforeStory = (window.attributes.flags and flag) != 0
                        protectWindow()
                        if ((window.attributes.flags and flag) == 0) {
                            result.error("PROTECTION", "Screen protection unavailable", null)
                            return@setMethodCallHandler
                        }
                        storyViews++
                    }
                    "leave" -> if (storyViews > 0) {
                        storyViews--
                        if (storyViews == 0) {
                            if (!secureBeforeStory) window.clearFlags(flag)
                            if (android.os.Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(true)
                        }
                    }
                    else -> { result.notImplemented(); return@setMethodCallHandler }
                }
                result.success(null)
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mancagram.app/info")
            .setMethodCallHandler { call, result ->
                if (call.method == "version") {
                    @Suppress("DEPRECATION")
                    val version = packageManager.getPackageInfo(packageName, 0).versionName
                    result.success(version)
                } else if (call.method == "build") {
                    @Suppress("DEPRECATION")
                    val version = packageManager.getPackageInfo(packageName, 0)
                    result.success(version.buildNumber().toString())
                } else if (call.method == "updateBase") {
                    result.success(applicationInfo.sourceDir)
                } else if (call.method == "installUpdate" || call.method == "updatePermission") {
                    updateAction(call, result)
                } else result.notImplemented()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"com.mancagram.app/photos").setMethodCallHandler { call, result -> photos(call,result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mancagram.app/document")
            .setMethodCallHandler { call, result ->
                if (call.method != "export" && call.method != "gallery") { result.notImplemented(); return@setMethodCallHandler }
                if (exportRequest != null) { result.error("busy","Busy",null); return@setMethodCallHandler }
                try {
                    val file = File(requireNotNull(call.argument<String>("path"))).canonicalFile
                    require(file.isFile && file.path.startsWith(filesDir.canonicalPath + "/td-") && file.path.contains("/files/"))
                    val name = File(requireNotNull(call.argument<String>("name"))).name
                    val mime = android.webkit.MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.').lowercase()) ?: "application/octet-stream"
                    if (call.method == "gallery" && android.os.Build.VERSION.SDK_INT >= 29) {
                        images.execute {
                            try {
                                val values = android.content.ContentValues().apply {
                                    put("_display_name", "mancAgram-${System.currentTimeMillis()}.jpg")
                                    put("mime_type", "image/jpeg")
                                    put("relative_path", "Pictures/mancAgram")
                                    put("is_pending", 1)
                                }
                                val uri = requireNotNull(contentResolver.insert(android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values))
                                try {
                                    requireNotNull(contentResolver.openOutputStream(uri)).use { output -> file.inputStream().use { it.copyTo(output) } }
                                    values.clear()
                                    values.put("is_pending", 0)
                                    check(contentResolver.update(uri, values, null, null) == 1)
                                    runOnUiThread { result.success(true) }
                                } catch (e: Exception) {
                                    contentResolver.delete(uri, null, null)
                                    throw e
                                }
                            } catch (_: Exception) {
                                runOnUiThread { result.error("photos","Speichern fehlgeschlagen",null) }
                            }
                        }
                        return@setMethodCallHandler
                    }
                    exportRequest = Pair(file, result)
                    destination.launch(android.content.Intent(android.content.Intent.ACTION_CREATE_DOCUMENT)
                        .setType(mime).addCategory(android.content.Intent.CATEGORY_OPENABLE)
                        .putExtra(android.content.Intent.EXTRA_TITLE, name))
                } catch (_: Exception) {
                    exportRequest = null
                    result.error("export","Unavailable",null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mancagram.app/alerts")
            .setMethodCallHandler { call, result ->
                if (call.method == "tone" || call.method == "stopTone") {
                    stopSample()
                    if (call.method == "tone") {
                        val uri = when (call.arguments) {
                            "chime","pulse","pearl","velvet","orbit","bell","echo","ring","crystal","drop","wood","opal","silk","dew","bamboo","hush","sonar","lumen","ripple","halo","bloom","radar","comet","prism","nova","pixel","spark","beacon","quartz","vector","flare" -> android.net.Uri.parse("android.resource://$packageName/raw/${call.arguments}")
                            else -> android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_NOTIFICATION)
                        }
                        runCatching {
                            val player = android.media.MediaPlayer()
                            sample = player
                            player.setAudioAttributes(android.media.AudioAttributes.Builder()
                                .setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION).build())
                            player.setDataSource(this,uri)
                            player.isLooping = false
                            player.setOnPreparedListener { if (sample === it) it.start() }
                            player.setOnCompletionListener { if (sample === it) stopSample() }
                            player.setOnErrorListener { p, _, _ -> if (sample === p) stopSample(); true }
                            player.prepareAsync()
                        }.onFailure { stopSample() }
                    }
                    result.success(null)
                    return@setMethodCallHandler
                }
                if (call.method != "listen") { result.notImplemented(); return@setMethodCallHandler }
                val intent = android.content.Intent(this, MessageService::class.java)
                try {
                    if (call.arguments == true) {
                        androidx.core.content.ContextCompat.startForegroundService(this, intent)
                    } else { stopService(intent) }
                    result.success(true)
                } catch (_: Exception) { result.error("service", "Unavailable", null) }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mancagram.app/media")
            .setMethodCallHandler { call, result ->
                if (call.method != "remux") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.arguments as String
                thread {
                    val output = runCatching {
                        val target = File.createTempFile("clip-", ".mp4", cacheDir)
                        try {
                            remux(path, target)
                            target.absolutePath
                        } catch (e: Exception) {
                            target.delete()
                            throw e
                        }
                    }
                    runOnUiThread {
                        output.fold({ result.success(it) }, { result.error("media", "Unsupported media", null) })
                    }
                }
            }
    }

    private fun remux(path: String, target: File) {
        val source = MediaExtractor()
        try {
            source.setDataSource(path)
            val sink = MediaMuxer(target.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            try {
                var video = false
                val tracks = mutableMapOf<Int, Int>()
                for (i in 0 until source.trackCount) {
                    val format = source.getTrackFormat(i)
                    val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                    if (mime.startsWith("video/")) {
                        require(!video && mime in setOf("video/avc", "video/hevc"))
                        video = true
                        if (format.containsKey("rotation-degrees")) {
                            sink.setOrientationHint(format.getInteger("rotation-degrees"))
                        }
                    } else if (mime.startsWith("audio/")) {
                        require(mime == "audio/mp4a-latm")
                    } else continue
                    tracks[i] = sink.addTrack(format)
                    source.selectTrack(i)
                }
                require(video)
                sink.start()
                val packet = ByteBuffer.allocateDirect(16 * 1024 * 1024)
                val info = MediaCodec.BufferInfo()
                val written = mutableSetOf<Int>()
                while (source.sampleTrackIndex >= 0) {
                    val track = source.sampleTrackIndex
                    require(source.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC.inv() == 0)
                    packet.clear()
                    val length = source.readSampleData(packet, 0)
                    require(length in 1..packet.capacity())
                    val flags = if (source.sampleFlags == MediaExtractor.SAMPLE_FLAG_SYNC) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0
                    info.set(0, length, source.sampleTime, flags)
                    sink.writeSampleData(tracks.getValue(track), packet, info)
                    written.add(track)
                    source.advance()
                }
                require(written == tracks.keys)
                sink.stop()
            } finally { sink.release() }
        } finally { source.release() }
    }
}
