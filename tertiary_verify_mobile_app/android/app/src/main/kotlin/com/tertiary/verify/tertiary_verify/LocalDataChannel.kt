package com.tertiary.verify.tertiary_verify

import android.content.Context
import android.util.AtomicFile
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileNotFoundException

/** Public directory and bookmark labels only. Report history has its own encrypted store. */
internal object LocalDataChannel {
    private val allowed = setOf("public-directory-v1", "student-bookmarks-v1")
    private const val MAX_BYTES = 10 * 1024 * 1024

    fun register(context: Context, messenger: BinaryMessenger) {
        val queue = messenger.makeBackgroundTaskQueue()
        MethodChannel(messenger, "tertiary_verify/local_data",
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE, queue)
            .setMethodCallHandler { call, result ->
                val key = call.argument<String>("key")
                if (key !in allowed) {
                    result.error("INVALID_KEY", "Unknown local data key", null)
                    return@setMethodCallHandler
                }
                val file = AtomicFile(File(context.noBackupFilesDir, "$key.json"))
                try {
                    when (call.method) {
                        "read" -> {
                            try {
                                val bytes = file.readFully()
                                require(bytes.size <= MAX_BYTES)
                                result.success(bytes.toString(Charsets.UTF_8))
                            } catch (_: FileNotFoundException) {
                                result.success(null)
                            }
                        }
                        "write" -> {
                            val bytes = requireNotNull(call.argument<String>("value")).toByteArray(Charsets.UTF_8)
                            require(bytes.size <= MAX_BYTES)
                            val stream = file.startWrite()
                            try {
                                stream.write(bytes)
                                file.finishWrite(stream)
                            } catch (e: Exception) {
                                file.failWrite(stream)
                                throw e
                            }
                            result.success(null)
                        }
                        "remove" -> { file.delete(); result.success(null) }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("LOCAL_DATA", "Local storage is unavailable", null)
                }
            }
    }
}
