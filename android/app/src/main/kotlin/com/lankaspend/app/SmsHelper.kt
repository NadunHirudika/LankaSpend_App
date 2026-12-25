package com.lankaspend.app

import android.content.Context
import android.database.Cursor
import android.net.Uri
import android.provider.Telephony
import org.json.JSONArray
import org.json.JSONObject

object SmsHelper {
    private const val PREFS_NAME = "lankaspend_sms_queue"
    private const val KEY_QUEUE = "pending_sms_json"
    private const val MAX_QUEUE_SIZE = 200

    /**
     * Reads inbox SMS messages received in the last [days] days via ContentResolver.
     * Requires android.permission.READ_SMS.
     */
    fun readInboxSms(context: Context, days: Int, limit: Int = 500): List<Map<String, Any>> {
        val results = mutableListOf<Map<String, Any>>()
        val cutoffMillis = System.currentTimeMillis() - (days.toLong() * 24L * 60L * 60L * 1000L)

        val uri: Uri = Telephony.Sms.Inbox.CONTENT_URI
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE
        )
        val selection = "${Telephony.Sms.DATE} >= ?"
        val selectionArgs = arrayOf(cutoffMillis.toString())
        val sortOrder = "${Telephony.Sms.DATE} DESC"

        var cursor: Cursor? = null
        try {
            cursor = context.contentResolver.query(
                uri,
                projection,
                selection,
                selectionArgs,
                sortOrder
            )

            if (cursor != null) {
                val idIdx = cursor.getColumnIndex(Telephony.Sms._ID)
                val addrIdx = cursor.getColumnIndex(Telephony.Sms.ADDRESS)
                val bodyIdx = cursor.getColumnIndex(Telephony.Sms.BODY)
                val dateIdx = cursor.getColumnIndex(Telephony.Sms.DATE)

                var count = 0
                while (cursor.moveToNext() && count < limit) {
                    val id = if (idIdx >= 0) cursor.getLong(idIdx) else count.toLong()
                    val sender = if (addrIdx >= 0) cursor.getString(addrIdx) ?: "" else ""
                    val body = if (bodyIdx >= 0) cursor.getString(bodyIdx) ?: "" else ""
                    val timestamp = if (dateIdx >= 0) cursor.getLong(dateIdx) else System.currentTimeMillis()

                    if (body.isNotBlank()) {
                        results.add(
                            mapOf(
                                "id" to id.toString(),
                                "sender" to sender,
                                "body" to body,
                                "timestamp" to timestamp
                            )
                        )
                        count++
                    }
                }
            }
        } catch (_: SecurityException) {
            return emptyList()
        } catch (_: Exception) {
            return emptyList()
        } finally {
            cursor?.close()
        }

        return results
    }

    /**
     * Persists an incoming SMS while the Flutter UI/engine is closed so it is never missed.
     */
    fun enqueuePendingSms(context: Context, sender: String, body: String, timestamp: Long) {
        try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val existingRaw = prefs.getString(KEY_QUEUE, "[]") ?: "[]"
            val array = try {
                JSONArray(existingRaw)
            } catch (_: Exception) {
                JSONArray()
            }

            val obj = JSONObject().apply {
                put("sender", sender)
                put("body", body)
                put("timestamp", timestamp)
            }
            array.put(obj)

            // Cap queue length to keep SharedPreferences tiny.
            val trimmed = if (array.length() > MAX_QUEUE_SIZE) {
                JSONArray().apply {
                    for (i in (array.length() - MAX_QUEUE_SIZE) until array.length()) {
                        put(array.get(i))
                    }
                }
            } else {
                array
            }

            prefs.edit().putString(KEY_QUEUE, trimmed.toString()).apply()
        } catch (_: Exception) {
            // Silently ignore storage errors in background receiver.
        }
    }

    /**
     * Returns and clears all queued background SMS entries.
     */
    fun drainPendingSms(context: Context): List<Map<String, Any>> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_QUEUE, "[]") ?: "[]"
        prefs.edit().remove(KEY_QUEUE).apply()

        val list = mutableListOf<Map<String, Any>>()
        try {
            val array = JSONArray(raw)
            for (i in 0 until array.length()) {
                val item = array.optJSONObject(i) ?: continue
                val sender = item.optString("sender", "")
                val body = item.optString("body", "")
                val timestamp = item.optLong("timestamp", System.currentTimeMillis())
                if (body.isNotBlank()) {
                    list.add(
                        mapOf(
                            "sender" to sender,
                            "body" to body,
                            "timestamp" to timestamp
                        )
                    )
                }
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return list
    }
}
