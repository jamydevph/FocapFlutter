package com.jamydevph.focapflutter

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

class SessionEndAlarm(private val context: Context) {

    private val alarms: AlarmManager = context.getSystemService(AlarmManager::class.java)
    private val rung = context.getSharedPreferences(RUNG_FILE_NAME, Context.MODE_PRIVATE)

    fun canScheduleExact(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()

    fun schedule(session: ActiveSession) {
        if (!session.endSoundOn) {
            cancel()
            return
        }
        val idleSafe = pendingIntent(IDLE_SAFE_REQUEST_CODE, session.sessionId)
        val exact = canScheduleExact() && runCatching {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, session.endsAtMillis, idleSafe)
        }.isSuccess
        if (exact) {
            cancel(CAPPED_REQUEST_CODE)
            return
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, session.endsAtMillis, idleSafe)
        alarms.setWindow(
            AlarmManager.RTC_WAKEUP,
            session.endsAtMillis,
            CAPPED_WINDOW_MILLIS,
            pendingIntent(CAPPED_REQUEST_CODE, session.sessionId),
        )
    }

    fun cancel() {
        cancel(IDLE_SAFE_REQUEST_CODE)
        cancel(CAPPED_REQUEST_CODE)
    }

    fun markRung(sessionId: String): Boolean {
        if (rung.getString(KEY_RUNG_SESSION_ID, null) == sessionId) return false
        rung.edit().putString(KEY_RUNG_SESSION_ID, sessionId).commit()
        return true
    }

    private fun cancel(requestCode: Int) {
        val existing = PendingIntent.getBroadcast(
            context,
            requestCode,
            baseIntent(),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarms.cancel(existing)
        existing.cancel()
    }

    private fun pendingIntent(requestCode: Int, sessionId: String): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            requestCode,
            baseIntent().putExtra(SessionEndReceiver.EXTRA_SESSION_ID, sessionId),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun baseIntent(): Intent =
        Intent(context, SessionEndReceiver::class.java).setAction(SessionEndReceiver.ACTION_SESSION_END)

    private companion object {
        const val IDLE_SAFE_REQUEST_CODE = 2101
        const val CAPPED_REQUEST_CODE = 2104
        const val CAPPED_WINDOW_MILLIS = 10 * 60 * 1000L
        const val RUNG_FILE_NAME = "focap_session_end"
        const val KEY_RUNG_SESSION_ID = "rungSessionId"
    }
}
