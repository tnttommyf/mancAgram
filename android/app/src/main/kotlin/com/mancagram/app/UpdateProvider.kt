package com.mancagram.app

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import kotlin.concurrent.thread

class UpdateProvider : FileProvider()

@Suppress("DEPRECATION")
internal fun PackageInfo.buildNumber(): Long =
    if (Build.VERSION.SDK_INT >= 28) longVersionCode else versionCode.toLong()

@Suppress("DEPRECATION")
private fun certificates(pkg: PackageInfo): Set<String> {
    val signatures = if (Build.VERSION.SDK_INT >= 28)
        requireNotNull(pkg.signingInfo).apkContentsSigners else pkg.signatures
    return requireNotNull(signatures).map { it.toCharsString() }.toSet().also { require(it.isNotEmpty()) }
}

@Suppress("DEPRECATION")
internal fun Activity.updateAction(call: MethodCall, result: MethodChannel.Result) {
    if (call.method == "updatePermission") {
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
            }
            result.success(null)
        } catch (_: Exception) { result.error("settings", null, null) }
        return
    }
    thread {
        val file = File(cacheDir, "manc-update/release.apk")
        try {
            val expected = requireNotNull(call.argument<String>("sha256"))
            val digest = MessageDigest.getInstance("SHA-256")
            file.inputStream().buffered().use { input ->
                val buffer = ByteArray(128 * 1024)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    digest.update(buffer, 0, count)
                }
            }
            require(digest.digest().joinToString("") { "%02x".format(it) } == expected)
            val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
            val installed = packageManager.getPackageInfo(packageName, flags)
            val apk = requireNotNull(packageManager.getPackageArchiveInfo(file.path, flags))
            require(apk.packageName == packageName && apk.versionName == call.argument<String>("version"))
            require(apk.buildNumber() == call.argument<Number>("build")?.toLong())
            require(apk.buildNumber() > installed.buildNumber())
            require(certificates(installed) == certificates(apk))
            runOnUiThread {
                try {
                    if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
                        result.success("permission")
                    } else {
                        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
                        startActivity(Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        })
                        result.success("opened")
                    }
                } catch (_: Exception) { result.error("installer", null, null) }
            }
        } catch (_: Exception) {
            runOnUiThread { result.error("incompatible", null, null) }
        }
    }
}
