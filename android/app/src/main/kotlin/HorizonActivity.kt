package com.horizonapp.horizon

import android.Manifest
import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.os.Build
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Activité principale. Elle expose à Flutter :
 *  - le capteur de lumière ambiante (canal "horizon/light") ;
 *  - le temps d'écran du téléphone, les rappels et les autorisations
 *    (canal "horizon/native").
 */
class HorizonActivity : FlutterActivity() {

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var lightListener: SensorEventListener? = null

    private fun sensorManager(): SensorManager =
        getSystemService(Context.SENSOR_SERVICE) as SensorManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "horizon/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasLightSensor" ->
                    result.success(sensorManager().getDefaultSensor(Sensor.TYPE_LIGHT) != null)

                "hasUsageAccess" -> result.success(hasUsageAccess())

                "openUsageAccessSettings" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(null)
                }

                "screenUsage" -> {
                    val days = call.argument<Int>("days") ?: 7
                    val nightStart = call.argument<Int>("nightStartHour") ?: 22
                    val nightEnd = call.argument<Int>("nightEndHour") ?: 6
                    if (!hasUsageAccess()) {
                        result.error("NO_ACCESS", "Accès au temps d'écran non autorisé", null)
                    } else {
                        result.success(ScreenUsage.compute(this, days, nightStart, nightEnd))
                    }
                }

                "notificationsEnabled" -> result.success(Reminders.notificationsEnabled(this))

                "requestNotificationPermission" -> requestNotificationPermission(result)

                "scheduleReminders" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                    Reminders.saveAndSchedule(this, args)
                    result.success(null)
                }

                "showTestNotification" -> {
                    Reminders.showTest(this)
                    result.success(null)
                }

                "screenDpi" -> {
                    val dm = resources.displayMetrics
                    result.success(mapOf("xdpi" to dm.xdpi.toDouble(), "ydpi" to dm.ydpi.toDouble()))
                }

                "frontCameraOptics" -> result.success(frontCameraOptics())

                "scrollMonitorEnabled" -> result.success(ScrollStats.isEnabled(this))

                "openAccessibilitySettings" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                    result.success(null)
                }

                "scrollStats" -> result.success(ScrollStats.read(this, call.argument<Int>("days") ?: 7))

                "clearScrollStats" -> {
                    ScrollStats.clear(this)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "horizon/light").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    val sink = events ?: return
                    val sensor = sensorManager().getDefaultSensor(Sensor.TYPE_LIGHT)
                    if (sensor == null) {
                        sink.error("NO_SENSOR", "Ce téléphone n'a pas de capteur de lumière", null)
                        return
                    }
                    stopLight()
                    val listener = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            sink.success(event.values[0].toDouble())
                        }

                        override fun onAccuracyChanged(s: Sensor?, accuracy: Int) {}
                    }
                    lightListener = listener
                    sensorManager().registerListener(listener, sensor, SensorManager.SENSOR_DELAY_UI)
                }

                override fun onCancel(arguments: Any?) = stopLight()
            }
        )
    }

    private fun stopLight() {
        lightListener?.let { sensorManager().unregisterListener(it) }
        lightListener = null
    }

    /** Focale et taille du capteur de la caméra avant (pour estimer les distances). */
    private fun frontCameraOptics(): Map<String, Any>? {
        return try {
            val cm = getSystemService(Context.CAMERA_SERVICE) as CameraManager
            for (id in cm.cameraIdList) {
                val ch = cm.getCameraCharacteristics(id)
                if (ch.get(CameraCharacteristics.LENS_FACING) != CameraCharacteristics.LENS_FACING_FRONT) continue
                val focal = ch.get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)?.firstOrNull() ?: continue
                val size = ch.get(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE) ?: continue
                if (focal <= 0f || size.width <= 0f) continue
                return mapOf(
                    "focalMm" to focal.toDouble(),
                    "sensorWidthMm" to size.width.toDouble(),
                    "sensorHeightMm" to size.height.toDouble(),
                )
            }
            null
        } catch (e: Exception) {
            null
        }
    }

    private fun hasUsageAccess(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(Reminders.notificationsEnabled(this))
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_REQUEST) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    override fun onDestroy() {
        stopLight()
        super.onDestroy()
    }

    companion object {
        private const val PERMISSION_REQUEST = 4242
    }
}
