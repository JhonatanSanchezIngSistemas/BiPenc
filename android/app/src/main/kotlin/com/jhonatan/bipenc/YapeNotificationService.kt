package com.jhonatan.bipenc

import android.app.Notification
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.plugin.common.EventChannel

/**
 * Listener nativo de notificaciones para Yape y Yape Audio.
 * Solo necesita permiso de Acceso a Notificaciones en el celular receptor de Yapes.
 */
class YapeNotificationService : NotificationListenerService() {

    companion object {
        private val PAQUETES_YAPE = setOf(
            "com.bcp.innovacxion.yapeapp",
            "com.yapeaudio.www.elchemo.com",
        )

        @Volatile
        var eventSink: EventChannel.EventSink? = null
        private val mainHandler = Handler(Looper.getMainLooper())
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val pkg = sbn?.packageName ?: return
        if (!PAQUETES_YAPE.contains(pkg)) return

        val notification = sbn.notification ?: return
        if ((notification.flags and Notification.FLAG_ONGOING_EVENT) != 0) return
        if ((notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim() ?: ""

        if (title.isEmpty() && text.isEmpty() && bigText.isEmpty()) return

        val payload = mapOf(
            "packageName" to pkg,
            "title" to title,
            "text" to text,
            "bigText" to bigText,
            "timestampMs" to sbn.postTime,
        )

        mainHandler.post {
            eventSink?.success(payload)
        }
    }
}
