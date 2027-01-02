package com.tertiary.verify.tertiary_verify

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileNotFoundException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Stores public-tracking capabilities encrypted with a device-only Keystore key.
 * File is excluded from Android Auto Backup and written atomically.
 */
internal class ReportHistoryChannel(context: Context) {
    private val file = AtomicFile(File(context.noBackupFilesDir, "report-history.v1"))
    private val alias = "tertiary_verify_report_history_v1"
    private val maxBytes = 1024 * 1024
    private fun keyStore(): KeyStore =
        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    private fun key(create: Boolean): SecretKey {
        val storedKey = keyStore().getKey(alias, null) as? SecretKey
        if (storedKey != null) return storedKey
        if (!create) throw IllegalStateException("Secure storage key unavailable")
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(
                    alias,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
                ).setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setRandomizedEncryptionRequired(true)
                    .setKeySize(256)
                    .build()
            )
            generateKey()
        }
    }

    private fun read(): String? {
        val encrypted = try {
            file.openRead().use { stream ->
                val data = stream.readBytes()
                require(data.size <= maxBytes + 64)
                data
            }
        } catch (_: FileNotFoundException) {
            return null
        }
        require(encrypted.size > 13)
        val ivLength = encrypted[0].toInt() and 0xff
        require(ivLength == 12 && encrypted.size >= 1 + ivLength + 16)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(
            Cipher.DECRYPT_MODE, key(false),
            GCMParameterSpec(128, encrypted.copyOfRange(1, 1 + ivLength))
        )
        return cipher.doFinal(encrypted, 1 + ivLength, encrypted.size - 1 - ivLength)
            .toString(Charsets.UTF_8)
    }

    private fun write(value: String) {
        val plain = value.toByteArray(Charsets.UTF_8)
        require(plain.size <= maxBytes)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key(true))
        val iv = cipher.iv
        require(iv.size == 12)
        val payload = byteArrayOf(iv.size.toByte()) + iv + cipher.doFinal(plain)
        val stream = file.startWrite()
        try {
            stream.write(payload)
            file.finishWrite(stream)
        } catch (e: Exception) {
            file.failWrite(stream)
            throw e
        }
    }

    private fun clear() {
        file.delete()
        if (file.baseFile.exists()) throw IllegalStateException("Unable to clear storage")
        keyStore().deleteEntry(alias)
    }

    companion object {
        fun register(context: Context, engine: FlutterEngine) {
            val storage = ReportHistoryChannel(context.applicationContext)
            MethodChannel(engine.dartExecutor.binaryMessenger, "tertiary_verify/report_history")
                .setMethodCallHandler { call, result ->
                    when (call.method) {
                        "read", "write", "clear" -> {
                            try {
                                when (call.method) {
                                    "read" -> result.success(storage.read())
                                    "write" -> {
                                        storage.write(call.arguments as? String
                                            ?: throw IllegalArgumentException("Invalid report history"))
                                        result.success(null)
                                    }
                                    "clear" -> {
                                        storage.clear()
                                        result.success(null)
                                    }
                                }
                            } catch (_: Exception) {
                                // Never expose the reference, encrypted payload, or key in errors.
                                result.error("report_history_unavailable", "Secure report history unavailable", null)
                            }
                        }
                        else -> result.notImplemented()
                    }
                }
        }
    }
}
