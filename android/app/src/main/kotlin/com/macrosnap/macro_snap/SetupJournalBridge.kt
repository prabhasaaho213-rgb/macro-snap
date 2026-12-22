package com.macrosnap.macro_snap

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.AtomicFile
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.util.concurrent.Executors

/** A small, private, atomic journal for completing setup before other stores start. */
class SetupJournalBridge(context: Context, messenger: BinaryMessenger) {
    private val directory = File(context.applicationContext.noBackupFilesDir, "setup_journal")
    private val channel = MethodChannel(messenger, "macrosnap/setup_journal")
    private val main = Handler(Looper.getMainLooper())

    companion object {
        // Keep operations ordered even if the activity is recreated.
        private val worker = Executors.newSingleThreadExecutor()
        private const val MAX_BYTES = 131072
    }

    init {
        channel.setMethodCallHandler { call, result ->
            val key = call.argument<String>("key")
            val value = call.argument<String>("value")
            if (key.isNullOrEmpty() || key.length > 512 ||
                call.method !in setOf("read", "write", "clear", "importIfAbsent", "clearIfUnchanged") ||
                (call.method in setOf("write", "importIfAbsent", "clearIfUnchanged") && (value == null ||
                    value.toByteArray(StandardCharsets.UTF_8).size > MAX_BYTES))) {
                result.error("invalid_request", "Invalid setup journal request", null)
                return@setMethodCallHandler
            }
            worker.execute {
                try {
                    val digest = MessageDigest.getInstance("SHA-256")
                        .digest(key.toByteArray(StandardCharsets.UTF_8))
                        .joinToString("") { "%02x".format(it.toInt() and 0xff) }
                    val file = AtomicFile(File(directory, digest))
                    val answer: String? = when (call.method) {
                        "read" -> {
                            try {
                                file.openRead().use { it.readBytes().toString(StandardCharsets.UTF_8) }
                            } catch (_: java.io.FileNotFoundException) {
                                null
                            }
                        }
                        "importIfAbsent" -> {
                            try {
                                file.openRead().use { it.readBytes().toString(StandardCharsets.UTF_8) }
                            } catch (_: java.io.FileNotFoundException) {
                                if (!directory.isDirectory && !directory.mkdirs()) {
                                    throw java.io.IOException("Cannot create setup journal directory")
                                }
                                val bytes = value!!.toByteArray(StandardCharsets.UTF_8)
                                val stream = file.startWrite()
                                try {
                                    stream.write(bytes)
                                    file.finishWrite(stream)
                                } catch (error: Exception) {
                                    file.failWrite(stream)
                                    throw error
                                }
                                file.openRead().use { it.readBytes().toString(StandardCharsets.UTF_8) }
                            }
                        }
                        "clearIfUnchanged" -> {
                            val current = try {
                                file.openRead().use { it.readBytes().toString(StandardCharsets.UTF_8) }
                            } catch (_: java.io.FileNotFoundException) {
                                null
                            }
                            if (current != value) {
                                "false"
                            } else {
                                val bytes = "null".toByteArray(StandardCharsets.UTF_8)
                                val stream = file.startWrite()
                                try {
                                    stream.write(bytes)
                                    file.finishWrite(stream)
                                } catch (error: Exception) {
                                    file.failWrite(stream)
                                    throw error
                                }
                                if (!file.openRead().use { it.readBytes().contentEquals(bytes) }) {
                                    throw java.io.IOException("Setup journal verification failed")
                                }
                                "true"
                            }
                        }
                        else -> {
                            if (!directory.isDirectory && !directory.mkdirs()) {
                                throw java.io.IOException("Cannot create setup journal directory")
                            }
                            // A tombstone prevents an older plugin journal from being imported again.
                            val bytes = (if (call.method == "clear") "null" else value!!)
                                .toByteArray(StandardCharsets.UTF_8)
                            val stream = file.startWrite()
                            try {
                                stream.write(bytes)
                                file.finishWrite(stream)
                            } catch (error: Exception) {
                                file.failWrite(stream)
                                throw error
                            }
                            if (!file.openRead().use { it.readBytes().contentEquals(bytes) }) {
                                throw java.io.IOException("Setup journal verification failed")
                            }
                            null
                        }
                    }
                    main.post { result.success(if (call.method == "clearIfUnchanged") answer == "true" else answer) }
                } catch (_: Exception) {
                    main.post { result.error("journal_io", "Could not access setup storage", null) }
                }
            }
        }
    }

    fun detach() {
        channel.setMethodCallHandler(null)
    }
}
