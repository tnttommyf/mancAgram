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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mancagram.app/document")
            .setMethodCallHandler { call, result ->
                if (call.method != "export") { result.notImplemented(); return@setMethodCallHandler }
                if (exportRequest != null) { result.error("busy","Busy",null); return@setMethodCallHandler }
                try {
                    val file = File(requireNotNull(call.argument<String>("path"))).canonicalFile
                    require(file.isFile && file.path.startsWith(filesDir.canonicalPath + "/td-") && file.path.contains("/files/"))
                    val name = File(requireNotNull(call.argument<String>("name"))).name
                    val mime = android.webkit.MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.').lowercase()) ?: "application/octet-stream"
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
                if (call.method == "tone") {
                    val uri = when (call.arguments) {
                        "chime", "pulse" -> android.net.Uri.parse("android.resource://$packageName/raw/${call.arguments}")
                        else -> android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_NOTIFICATION)
                    }
                    runCatching { android.media.RingtoneManager.getRingtone(this, uri)?.play() }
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
