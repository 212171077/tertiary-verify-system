package com.tertiary.verify.tertiary_verify

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

class VerificationShareProvider : FileProvider()

/** Only exposes generated public-directory PNGs through a narrowly scoped provider. */
object VerificationShare {
    fun register(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, "tertiary_verify/verification_share")
            .setMethodCallHandler { call, result ->
                if (call.method != "shareImage") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val png = call.argument<ByteArray>("png")
                if (png == null || png.isEmpty() || png.size > 16 * 1024 * 1024) {
                    result.error("INVALID_IMAGE", "Invalid verification image.", null)
                    return@setMethodCallHandler
                }

                var output: File? = null
                try {
                    val folder = File(activity.cacheDir, "verification-share")
                    check(folder.isDirectory || folder.mkdirs())
                    // Do not revoke/delete the card immediately: the chosen app may
                    // read the granted URI asynchronously after the chooser returns.
                    val cutoff = System.currentTimeMillis() - 24 * 60 * 60 * 1000L
                    folder.listFiles()?.filter { it.isFile && it.lastModified() < cutoff }
                        ?.forEach { it.delete() }
                    output = File.createTempFile("tertiary-verification-", ".png", folder)
                    output.writeBytes(png)
                    val uri = FileProvider.getUriForFile(
                        activity, "${activity.packageName}.verification.share", output
                    )
                    val intent = Intent(Intent.ACTION_SEND).apply {
                        type = "image/png"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newUri(activity.contentResolver, "Verification details", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    activity.startActivity(Intent.createChooser(intent, "Share verification details"))
                    result.success(null)
                } catch (_: Exception) {
                    output?.delete()
                    result.error("SHARE_UNAVAILABLE", "Image sharing is unavailable.", null)
                }
            }
    }
}
