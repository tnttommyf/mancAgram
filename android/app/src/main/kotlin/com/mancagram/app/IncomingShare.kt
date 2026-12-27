package com.mancagram.app

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

internal class IncomingShare(private val activity: Activity) {
    private var channel: MethodChannel? = null
    private val waiting = ArrayDeque<Map<String, Any>>()
    companion object {
        private val worker = Executors.newSingleThreadExecutor()
    }

    fun bind(engine: FlutterEngine) {
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "com.mancagram.app/incoming")
        channel?.setMethodCallHandler { call, result ->
            if (call.method == "take") result.success(waiting.removeFirstOrNull())
            else result.notImplemented()
        }
        accept(activity.intent)
    }

    @Suppress("DEPRECATION")
    fun accept(intent: Intent?) {
        if (intent == null || intent.action !in listOf(Intent.ACTION_SEND, Intent.ACTION_SEND_MULTIPLE)) return
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        activity.setIntent(Intent(Intent.ACTION_MAIN))
        worker.execute {
            val root = File(activity.cacheDir, "shared-inbox")
            val dir = File(root, java.util.UUID.randomUUID().toString())
            val data: Map<String, Any> = try {
                root.listFiles()?.filter { it.lastModified() < System.currentTimeMillis() - 86400000L }
                    ?.forEach { it.deleteRecursively() }
                val links = linkedSetOf<Uri>()
                val texts = linkedSetOf<String>()
                intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.let { texts.add(it) }
                if (intent.action == Intent.ACTION_SEND_MULTIPLE) {
                    intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.let { links.addAll(it) }
                } else intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)?.let { links.add(it) }
                intent.clipData?.let { clip ->
                    for (n in 0 until clip.itemCount) {
                        val item = clip.getItemAt(n)
                        val uri = item.uri
                        if (uri?.scheme == "https" || uri?.scheme == "http") texts.add(uri.toString())
                        else if (uri != null) links.add(uri)
                        item.text?.toString()?.let { texts.add(it) }
                    }
                }
                check(links.size <= 50)
                var remaining = minOf(activity.cacheDir.usableSpace / 2, 2000000000L)
                val paths = links.mapIndexed { i, uri ->
                    require(uri.scheme == "content")
                    val provider = activity.packageManager.resolveContentProvider(uri.authority ?: "", 0)
                    require(provider?.applicationInfo?.uid != android.os.Process.myUid())
                    require(uri.authority != activity.packageName + ".updates")
                    check(activity.checkUriPermission(uri, android.os.Process.myPid(), android.os.Process.myUid(),
                        Intent.FLAG_GRANT_READ_URI_PERMISSION) == PackageManager.PERMISSION_GRANTED)
                    val resolver = activity.contentResolver
                    val mime = resolver.getType(uri) ?: ""
                    val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: "bin"
                    val display = runCatching {
                        resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                            if (it.moveToFirst()) it.getString(0) else null
                        }
                    }.getOrNull()
                    val safe = display?.replace(Regex("[^\\p{L}\\p{N}._ -]"), "_")?.trim(' ','.')?.takeLast(70).orEmpty()
                    val name = if (safe.contains('.')) safe else "Datei-$i.$ext"
                    val sub = File(dir, i.toString())
                    check(sub.mkdirs())
                    val out = File(sub, name)
                    resolver.openInputStream(uri)!!.use { src ->
                        out.outputStream().use { dest ->
                            val buf = ByteArray(65536)
                            while (true) {
                                val n = src.read(buf)
                                if (n < 0) break
                                remaining -= n
                                check(remaining >= 0)
                                dest.write(buf, 0, n)
                            }
                        }
                    }
                    check(out.length() > 0)
                    out.path
                }
                val text = texts.joinToString("\n")
                check(text.isNotBlank() || paths.isNotEmpty())
                mapOf("files" to paths, "text" to text)
            } catch (_: Exception) {
                dir.deleteRecursively()
                mapOf("error" to true)
            }
            activity.runOnUiThread {
                waiting.addLast(data)
                channel?.invokeMethod("available", null)
            }
        }
    }
}
