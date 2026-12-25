package com.lankaspend.app

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Extends FlutterFragmentActivity as required by local_auth for BiometricPrompt.
 * Exposes the native Kotlin SMS bridge via MethodChannel and EventChannel.
 */
class MainActivity : FlutterFragmentActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.lankaspend.app/sms_bridge"
        private const val EVENT_CHANNEL = "com.lankaspend.app/sms_events"
        private const val SMS_PERMISSION_REQUEST_CODE = 4201
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasSmsPermissions" -> {
                    result.success(hasAllSmsPermissions())
                }

                "requestSmsPermissions" -> {
                    if (hasAllSmsPermissions()) {
                        result.success(true)
                    } else {
                        if (pendingPermissionResult != null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        pendingPermissionResult = result
                        val permissions = mutableListOf(
                            Manifest.permission.RECEIVE_SMS,
                            Manifest.permission.READ_SMS
                        )
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            permissions.add(Manifest.permission.POST_NOTIFICATIONS)
                        }
                        ActivityCompat.requestPermissions(
                            this,
                            permissions.toTypedArray(),
                            SMS_PERMISSION_REQUEST_CODE
                        )
                    }
                }

                "scanPastSms" -> {
                    if (!hasReadSmsPermission()) {
                        result.error(
                            "PERMISSION_DENIED",
                            "READ_SMS permission is required to scan past messages.",
                            null
                        )
                        return@setMethodCallHandler
                    }
                    val days = call.argument<Int>("days") ?: 30
                    val limit = call.argument<Int>("limit") ?: 500
                    ioExecutor.execute {
                        val messages = SmsHelper.readInboxSms(applicationContext, days, limit)
                        runOnUiThread {
                            result.success(messages)
                        }
                    }
                }

                "drainPendingSms" -> {
                    ioExecutor.execute {
                        val pending = SmsHelper.drainPendingSms(applicationContext)
                        runOnUiThread {
                            result.success(pending)
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    SmsBroadcastReceiver.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    SmsBroadcastReceiver.eventSink = null
                }
            }
        )
    }

    private fun hasReadSmsPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_SMS
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasAllSmsPermissions(): Boolean {
        val receiveGranted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECEIVE_SMS
        ) == PackageManager.PERMISSION_GRANTED
        return receiveGranted && hasReadSmsPermission()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == SMS_PERMISSION_REQUEST_CODE) {
            val granted = hasAllSmsPermissions()
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    override fun onDestroy() {
        SmsBroadcastReceiver.eventSink = null
        ioExecutor.shutdown()
        super.onDestroy()
    }
}
