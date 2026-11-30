package com.jamydevph.focapflutter

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class SessionEndReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_SESSION_END) return
        val sessionId = intent.getStringExtra(EXTRA_SESSION_ID) ?: return
        val session = SessionStore(context).read() ?: return
        if (session.sessionId != sessionId || !session.endSoundOn) return
        val alarm = SessionEndAlarm(context)
        if (session.isRunningAt(System.currentTimeMillis())) {
            runCatching { alarm.schedule(session) }
                .onFailure { Log.w(LOG_TAG, "Session-end alarm could not be set again", it) }
            return
        }
        runCatching { alarm.cancel() }
        if (!alarm.markRung(sessionId)) return
        runCatching { SessionEndNotification(context).post() }
            .onFailure { Log.w(LOG_TAG, "Session-end notification failed", it) }
    }

    companion object {
        const val ACTION_SESSION_END = "com.jamydevph.focapflutter.SESSION_END"
        const val EXTRA_SESSION_ID = "sessionId"
        private const val LOG_TAG = "FocapSessionEnd"
    }
}
