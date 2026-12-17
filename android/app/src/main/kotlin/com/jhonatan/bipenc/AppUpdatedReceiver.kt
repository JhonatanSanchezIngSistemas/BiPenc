package com.jhonatan.bipenc

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * Receiver que se dispara cuando Android reemplaza el paquete BiPenc tras una
 * actualización OTA. Intenta relanzar [MainActivity] y muestra una notificación
 * local de respaldo de alta prioridad para dispositivos Android 10+.
 */
class AppUpdatedReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "BiPencOtaReceiver"
        private const val CHANNEL_ID = "bipenc_ota_updates"
        private const val CHANNEL_NAME = "Actualizaciones BiPenc"
        private const val NOTIFICATION_ID = 4109
    }

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_MY_PACKAGE_REPLACED) return

        val launchIntent = buildLaunchIntent(context)
        tryRelaunchActivity(context, launchIntent)
        showUpdateNotification(context, launchIntent)
    }

    private fun buildLaunchIntent(context: Context): Intent {
        return Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
    }

    private fun tryRelaunchActivity(context: Context, launchIntent: Intent) {
        try {
            context.startActivity(launchIntent)
        } catch (e: Exception) {
            Log.w(TAG, "Relanzamiento en segundo plano restringido por Android: ${e.message}")
        }
    }

    private fun showUpdateNotification(context: Context, launchIntent: Intent) {
        ensureNotificationChannel(context)
        if (!canPostNotifications(context)) return

        val pendingIntent = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle("BiPenc actualizado")
            .setContentText("Toca para abrir")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
        } catch (e: SecurityException) {
            Log.w(TAG, "Sin permiso para mostrar notificación de actualización: ${e.message}")
        }
    }

    private fun ensureNotificationChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Notificaciones de finalización de actualizaciones OTA de BiPenc"
        }
        manager.createNotificationChannel(channel)
    }

    private fun canPostNotifications(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
    }
}
