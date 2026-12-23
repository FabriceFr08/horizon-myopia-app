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
 * Activité principale. L'interface est écrite en Flutter (Dart) ; cette
 * classe lui donne accès à ce que seul Android sait faire, par deux canaux :
 *  - "horizon/light" (EventChannel) : flux continu du capteur de lumière
 *    ambiante, en lux ;
 *  - "horizon/native" (MethodChannel) : appels ponctuels pour le temps
 *    d'écran, les rappels, les autorisations, la caméra et le suivi du scroll.
 *
 * Côté Dart, ces canaux sont utilisés par lib/platform/native_bridge.dart.
 * Aucune donnée ne quitte le téléphone : tout est renvoyé à Flutter et
 * stocké dans la base locale.
 */
class HorizonActivity : FlutterActivity() {

    /** Réponse en attente pendant que la fenêtre d'autorisation est ouverte. */
    private var pendingPermissionResult: MethodChannel.Result? = null

    /** Écouteur du capteur de lumière, actif seulement quand Flutter écoute. */
    private var lightListener: SensorEventListener? = null

    private fun sensorManager(): SensorManager =
        getSystemService(Context.SENSOR_SERVICE) as SensorManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // Chaque nom de méthode correspond à une fonction de NativeBridge (Dart).
        MethodChannel(messenger, "horizon/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasLightSensor" ->
                    result.success(sensorManager().getDefaultSensor(Sensor.TYPE_LIGHT) != null)

                "hasUsageAccess" -> result.success(hasUsageAccess())

                "openUsageAccessSettings" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(null)
                }

                // Temps d'écran par jour, dont la part « de nuit » (par défaut
                // de 22 h à 6 h). Nécessite l'accès aux données d'utilisation,
                // une autorisation spéciale que l'utilisateur donne dans les
                // réglages (voir openUsageAccessSettings).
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

                // Enregistre les réglages des rappels (avec les textes déjà
                // traduits par Flutter) et programme les alarmes Android.
                "scheduleReminders" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                    Reminders.saveAndSchedule(this, args)
                    result.success(null)
                }

                "showTestNotification" -> {
                    Reminders.showTest(this)
                    result.success(null)
                }

                // Densité réelle de l'écran, pour estimer la taille des « E »
                // du contrôle de la vue avant toute calibration.
                "screenDpi" -> {
                    val dm = resources.displayMetrics
                    result.success(mapOf("xdpi" to dm.xdpi.toDouble(), "ydpi" to dm.ydpi.toDouble()))
                }

                "frontCameraOptics" -> result.success(frontCameraOptics())

                // Suivi du scroll : il repose sur un service d'accessibilité
                // (ScrollMonitorService) que l'utilisateur active lui-même.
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

        // Capteur de lumière : on ne l'écoute que lorsqu'un écran Flutter
        // s'abonne (audit d'éclairage, banque de lumière), pour économiser
        // la batterie, et on l'arrête dès qu'il se désabonne.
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

    /** Arrête l'écoute du capteur de lumière, s'il était écouté. */
    private fun stopLight() {
        lightListener?.let { sensorManager().unregisterListener(it) }
        lightListener = null
    }

    /**
     * Focale et taille du capteur de la caméra avant, lues dans les
     * caractéristiques Camera2. Elles servent à convertir l'écart entre les
     * yeux, mesuré en pixels sur la photo, en distance réelle (voir
     * lib/services/face_tracker.dart). Renvoie null si le téléphone ne les
     * fournit pas : Flutter utilise alors un champ de vision typique.
     */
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

    /**
     * Vrai si l'utilisateur a autorisé Horizon à lire les données
     * d'utilisation (Réglages > Accès aux données d'utilisation). Ce n'est
     * pas une autorisation classique : elle se vérifie via AppOpsManager.
     */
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

    /**
     * Demande l'autorisation d'afficher des notifications (obligatoire depuis
     * Android 13). La réponse arrive plus tard dans onRequestPermissionsResult,
     * d'où la réponse Flutter gardée en attente.
     */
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
