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
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mancagram.app/alerts")
            .setMethodCallHandler { call, result ->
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
