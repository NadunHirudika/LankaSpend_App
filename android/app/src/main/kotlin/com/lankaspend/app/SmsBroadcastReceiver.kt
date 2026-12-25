package com.lankaspend.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import io.flutter.plugin.common.EventChannel

/**
 * Native BroadcastReceiver capturing incoming bank SMS messages in real time.
 * Works both while the app is open (streams via EventChannel) and when closed
 * (queues into SharedPreferences for processing on next launch).
 */
class SmsBroadcastReceiver : BroadcastReceiver() {

    companion object {
        @Volatile
        var eventSink: EventChannel.EventSink? = null
        private val mainHandler = Handler(Looper.getMainLooper())
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        val messages = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (_: Exception) {
            return
        }

        if (messages.isNullOrEmpty()) return

        // Group multipart SMS segments by sender so long bank alerts stay intact.
        val groupedBodies = linkedMapOf<String, StringBuilder>()
        val groupedTimestamps = linkedMapOf<String, Long>()

        for (sms in messages) {
            val sender = sms.displayOriginatingAddress ?: sms.originatingAddress ?: "UNKNOWN"
            val bodyPart = sms.displayMessageBody ?: sms.messageBody ?: ""
            val timestamp = sms.timestampMillis.takeIf { it > 0L } ?: System.currentTimeMillis()

            groupedBodies.getOrPut(sender) { StringBuilder() }.append(bodyPart)
            groupedTimestamps.putIfAbsent(sender, timestamp)
        }

        for ((sender, builder) in groupedBodies) {
            val fullBody = builder.toString().trim()
            if (fullBody.isEmpty()) continue
            val timestamp = groupedTimestamps[sender] ?: System.currentTimeMillis()

            val payload = mapOf(
                "sender" to sender,
                "body" to fullBody,
                "timestamp" to timestamp
            )

            val sink = eventSink
            if (sink != null) {
                mainHandler.post {
                    try {
                        sink.success(payload)
                    } catch (_: Exception) {
                        SmsHelper.enqueuePendingSms(context, sender, fullBody, timestamp)
                    }
                }
            } else {
                SmsHelper.enqueuePendingSms(context, sender, fullBody, timestamp)
            }
        }
    }
}
