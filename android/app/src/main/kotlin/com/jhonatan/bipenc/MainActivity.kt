package com.jhonatan.bipenc

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val btChannel = "com.jhonatan.bipenc/bluetooth"
    private val yapeControlChannel = "com.jhonatan.bipenc/yape_control"
    private val yapeEventsChannel = "com.jhonatan.bipenc/yape_events"
    private val reqEnableBt = 1099
    private var pendingBtResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, btChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "requestEnableBluetooth") {
                    handleRequestEnableBluetooth(result)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, yapeControlChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNotificationAccessEnabled" -> result.success(isNotificationListenerEnabled())
                    "openNotificationSettings" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, yapeEventsChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    YapeNotificationService.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    YapeNotificationService.eventSink = null
                }
            })
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        val expected = ComponentName(this, YapeNotificationService::class.java).flattenToString()
        return enabled.split(':').any { it.equals(expected, ignoreCase = true) }
    }

    private fun handleRequestEnableBluetooth(result: MethodChannel.Result) {
        try {
            val manager = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
            val adapter = manager?.adapter ?: BluetoothAdapter.getDefaultAdapter()
            if (adapter == null) {
                result.success(false)
                return
            }
            if (adapter.isEnabled) {
                result.success(true)
                return
            }
            pendingBtResult?.success(false)
            pendingBtResult = result
            val intent = Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE)
            @Suppress("DEPRECATION")
            startActivityForResult(intent, reqEnableBt)
        } catch (e: SecurityException) {
            result.error("BT_PERMISSION", e.message, null)
        } catch (e: Exception) {
            result.error("BT_ERROR", e.message, null)
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == reqEnableBt) {
            pendingBtResult?.success(resultCode == Activity.RESULT_OK)
            pendingBtResult = null
        }
    }
}
