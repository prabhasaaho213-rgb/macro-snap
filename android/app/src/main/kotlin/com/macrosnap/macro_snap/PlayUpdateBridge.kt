package com.macrosnap.macro_snap

import android.app.Activity
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

internal class PlayUpdateBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val manager by lazy { AppUpdateManagerFactory.create(activity.applicationContext) }
    private val options = AppUpdateOptions.newBuilder(AppUpdateType.FLEXIBLE).build()
    private val methods = MethodChannel(messenger, "macrosnap/play_update")
    private val events = EventChannel(messenger, "macrosnap/play_update/events")
    private var sink: EventChannel.EventSink? = null
    private val listener = InstallStateUpdatedListener { state ->
        val phase = updatePhase(state.installStatus()) ?: return@InstallStateUpdatedListener
        sink?.success(snapshot(phase, state.bytesDownloaded(), state.totalBytesToDownload()))
    }

    init {
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, eventSink: EventChannel.EventSink?) {
                sink = eventSink
                if (eventSink != null) manager.registerListener(listener)
            }

            override fun onCancel(arguments: Any?) = stopListening()
        })
        methods.setMethodCallHandler { call, result ->
            when (call.method) {
                "check" -> check(result)
                "start" -> start(result)
                "complete" -> manager.completeUpdate()
                    .addOnSuccessListener { result.success(true) }
                    .addOnFailureListener { result.success(false) }
                else -> result.notImplemented()
            }
        }
    }

    private fun check(result: MethodChannel.Result) {
        manager.appUpdateInfo
            .addOnSuccessListener { info ->
                val phase = updatePhase(info.installStatus())?.takeUnless { it == "interrupted" } ?: if (
                    info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE
                ) "available" else "none"
                result.success(snapshot(phase, info.bytesDownloaded(), info.totalBytesToDownload()) + mapOf(
                    "version" to info.availableVersionCode(),
                    "flexible" to info.isUpdateTypeAllowed(options),
                ))
            }
            .addOnFailureListener { result.success(null) }
    }

    private fun start(result: MethodChannel.Result) {
        // An AppUpdateInfo can launch only one flow. Always fetch a new one
        // when a user retries or when the last prompt was dismissed.
        manager.appUpdateInfo
            .addOnSuccessListener { info ->
                if (activity.isFinishing || activity.isDestroyed ||
                    info.updateAvailability() != UpdateAvailability.UPDATE_AVAILABLE ||
                    !info.isUpdateTypeAllowed(options)
                ) {
                    result.success(false)
                    return@addOnSuccessListener
                }
                manager.startUpdateFlow(info, activity, options)
                    .addOnSuccessListener { result.success(it == Activity.RESULT_OK) }
                    .addOnFailureListener { result.success(false) }
            }
            .addOnFailureListener { result.success(false) }
    }

    private fun updatePhase(status: Int): String? = when (status) {
        InstallStatus.PENDING, InstallStatus.DOWNLOADING -> "downloading"
        InstallStatus.DOWNLOADED -> "ready"
        InstallStatus.INSTALLING -> "installing"
        InstallStatus.FAILED, InstallStatus.CANCELED -> "interrupted"
        InstallStatus.INSTALLED -> "none"
        else -> null
    }

    private fun snapshot(phase: String, downloaded: Long, total: Long): Map<String, Any> = mapOf(
        "phase" to phase,
        "downloaded" to downloaded,
        "total" to total,
    )

    private fun stopListening() {
        if (sink != null) manager.unregisterListener(listener)
        sink = null
    }

    fun close() {
        stopListening()
        events.setStreamHandler(null)
        methods.setMethodCallHandler(null)
    }
}
