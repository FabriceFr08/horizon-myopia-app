package com.horizonapp.horizon

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.graphics.drawable.Icon
import android.os.Build
import android.os.PowerManager
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Rappels locaux : pauses 20-20-20, lumière du jour, rappel du soir.
 * Tout est calculé sur le téléphone ; aucune donnée n'est envoyée.
 *
 * Fonctionnement : Flutter envoie les réglages (saveAndSchedule), qui sont
 * gardés dans des SharedPreferences ; AlarmManager réveille ensuite
 * ReminderReceiver aux heures prévues, même si l'app est fermée. Les alarmes
 * sont « inexactes » : Android peut les décaler de quelques minutes pour
 * économiser la batterie, ce qui est sans importance ici.
 */
object Reminders {
    private const val CHANNEL_ID = "horizon_reminders"
    private const val PREFS = "horizon_reminders"

    const val ACTION_PAUSE = "com.horizonapp.horizon.PAUSE"
    const val ACTION_OUTDOOR = "com.horizonapp.horizon.OUTDOOR"
    const val ACTION_NIGHT = "com.horizonapp.horizon.NIGHT"
    const val ACTION_PAUSE_DONE = "com.horizonapp.horizon.PAUSE_DONE"

    const val NOTIF_PAUSE = 1001
    private const val NOTIF_OUTDOOR = 1002
    private const val NOTIF_NIGHT = 1003
    private const val NOTIF_TEST = 1004

    /** Objectif de lumière du jour : 2 h par jour, comme dans le reste de l'app. */
    private const val OUTDOOR_GOAL_MINUTES = 120

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /**
     * Textes par défaut (en français). Ils servent tant que Flutter n'a pas
     * envoyé les textes dans la langue choisie par l'utilisateur.
     */
    private val defaults = mapOf(
        "channel" to "Rappels Horizon",
        "pauseTitle" to "Pause 20-20-20",
        "pauseBody" to "Regarde un point situé à au moins 6 mètres pendant 20 secondes.",
        "pauseAction" to "C'est fait",
        "outdoorTitle" to "Lumière du jour",
        "outdoorBody" to "Il te manque {0} min dehors aujourd'hui. Même une courte sortie compte.",
        "nightTitle" to "Mode soirée",
        "nightBody" to "Baisse la luminosité, garde une lampe allumée et éloigne l'écran avant de dormir.",
        "testBody" to "Les rappels fonctionnent.",
    )

    /** Texte d'une notification : version traduite enregistrée, sinon défaut. */
    private fun label(ctx: Context, key: String): String =
        prefs(ctx).getString("text_$key", null) ?: defaults[key] ?: ""

    private fun manager(ctx: Context) =
        ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun notificationsEnabled(ctx: Context): Boolean = manager(ctx).areNotificationsEnabled()

    private fun bool(m: Map<*, *>, k: String, d: Boolean) = m[k] as? Boolean ?: d
    private fun int(m: Map<*, *>, k: String, d: Int) = (m[k] as? Number)?.toInt() ?: d

    /**
     * Enregistre les réglages reçus de Flutter (rappels actifs, fréquence,
     * plage horaire, heures des rappels, textes traduits), puis reprogramme
     * les alarmes.
     */
    fun saveAndSchedule(ctx: Context, config: Map<*, *>) {
        prefs(ctx).edit()
            .putBoolean("pauses", bool(config, "pauses", false))
            .putInt("pauseInterval", int(config, "pauseInterval", 20))
            .putInt("activeStart", int(config, "activeStart", 8))
            .putInt("activeEnd", int(config, "activeEnd", 22))
            .putBoolean("outdoor", bool(config, "outdoor", false))
            .putInt("outdoorHour", int(config, "outdoorHour", 16))
            .putBoolean("night", bool(config, "night", false))
            .putInt("nightHour", int(config, "nightHour", 22))
            .apply()
        // Textes dans la langue choisie dans l'app.
        val texts = config["texts"] as? Map<*, *>
        if (texts != null) {
            val e = prefs(ctx).edit()
            for ((k, v) in texts) if (k is String && v is String) e.putString("text_$k", v)
            e.apply()
        }
        schedule(ctx)
    }

    /** (Re)programme toutes les alarmes selon les réglages enregistrés. */
    fun schedule(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val p = prefs(ctx)

        val pausePi = alarmIntent(ctx, ACTION_PAUSE, 1)
        am.cancel(pausePi)
        if (p.getBoolean("pauses", false)) {
            val interval = p.getInt("pauseInterval", 20).coerceAtLeast(5) * 60_000L
            // RTC (sans réveil) : le rappel n'a de sens que si le téléphone est utilisé.
            am.setInexactRepeating(
                AlarmManager.RTC, System.currentTimeMillis() + interval, interval, pausePi
            )
        }
        daily(ctx, am, ACTION_OUTDOOR, 2, p.getBoolean("outdoor", false), p.getInt("outdoorHour", 16))
        daily(ctx, am, ACTION_NIGHT, 3, p.getBoolean("night", false), p.getInt("nightHour", 22))
    }

    /**
     * Programme (ou annule, si [enabled] est faux) une alarme quotidienne à
     * [hour] h. Si l'heure est déjà passée aujourd'hui, elle part demain.
     */
    private fun daily(ctx: Context, am: AlarmManager, action: String, code: Int, enabled: Boolean, hour: Int) {
        val pi = alarmIntent(ctx, action, code)
        am.cancel(pi)
        if (!enabled) return
        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, hour)
        cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        if (cal.timeInMillis <= System.currentTimeMillis()) cal.add(Calendar.DAY_OF_YEAR, 1)
        am.setInexactRepeating(AlarmManager.RTC_WAKEUP, cal.timeInMillis, AlarmManager.INTERVAL_DAY, pi)
    }

    /**
     * Intention qui réveille ReminderReceiver avec [action]. Le [code] doit
     * être unique par alarme, sinon Android confondrait deux alarmes.
     */
    private fun alarmIntent(ctx: Context, action: String, code: Int): PendingIntent {
        val i = Intent(ctx, ReminderReceiver::class.java).setAction(action)
        return PendingIntent.getBroadcast(
            ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    // ---- Réactions aux alarmes ----

    /**
     * Rappel de pause : envoyé seulement pendant la plage horaire choisie et
     * si l'écran est allumé (inutile de rappeler une pause à quelqu'un qui
     * n'utilise pas son téléphone). Le bouton « C'est fait » compte la pause.
     */
    fun onPauseAlarm(ctx: Context) {
        val p = prefs(ctx)
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        if (hour < p.getInt("activeStart", 8) || hour >= p.getInt("activeEnd", 22)) return
        val power = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!power.isInteractive) return // écran éteint : pas besoin de pause

        val donePi = alarmIntent(ctx, ACTION_PAUSE_DONE, 10)
        val action = Notification.Action.Builder(
            Icon.createWithResource(ctx, android.R.drawable.ic_menu_view), label(ctx, "pauseAction"), donePi
        ).build()
        notify(ctx, NOTIF_PAUSE, label(ctx, "pauseTitle"), label(ctx, "pauseBody"), action)
    }

    /** Rappel de lumière du jour : seulement si l'objectif de 2 h n'est pas atteint. */
    fun onOutdoorAlarm(ctx: Context) {
        val minutes = HorizonDb.outdoorMinutesToday(ctx)
        if (minutes >= OUTDOOR_GOAL_MINUTES) return
        val missing = OUTDOOR_GOAL_MINUTES - minutes
        notify(
            ctx, NOTIF_OUTDOOR, label(ctx, "outdoorTitle"),
            label(ctx, "outdoorBody").replace("{0}", missing.toString()),
            null
        )
    }

    /** Rappel du soir : baisser la luminosité, allumer une lampe, poser l'écran. */
    fun onNightAlarm(ctx: Context) {
        notify(ctx, NOTIF_NIGHT, label(ctx, "nightTitle"), label(ctx, "nightBody"), null)
    }

    /** Bouton « C'est fait » : +1 pause dans la base, et la notification disparaît. */
    fun onPauseDone(ctx: Context) {
        HorizonDb.addPause(ctx)
        manager(ctx).cancel(NOTIF_PAUSE)
    }

    /** Notification de test, pour vérifier que les rappels s'affichent bien. */
    fun showTest(ctx: Context) {
        notify(ctx, NOTIF_TEST, "Horizon", label(ctx, "testBody"), null)
    }

    private fun notify(ctx: Context, id: Int, title: String, text: String, action: Notification.Action?) {
        if (!notificationsEnabled(ctx)) return
        val nm = manager(ctx)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, label(ctx, "channel"), NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: Intent()
        val contentPi = PendingIntent.getActivity(
            ctx, id, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(ctx, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(ctx)
        }
        builder
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setContentIntent(contentPi)
        if (action != null) builder.addAction(action)
        nm.notify(id, builder.build())
    }
}

/** Reçoit les alarmes programmées par Reminders et déclenche le bon rappel. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Reminders.ACTION_PAUSE -> Reminders.onPauseAlarm(context)
            Reminders.ACTION_OUTDOOR -> Reminders.onOutdoorAlarm(context)
            Reminders.ACTION_NIGHT -> Reminders.onNightAlarm(context)
            Reminders.ACTION_PAUSE_DONE -> Reminders.onPauseDone(context)
        }
    }
}

/** Les alarmes sont effacées au redémarrage : on les reprogramme. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) Reminders.schedule(context)
    }
}

/**
 * Accès direct (lecture/écriture minimale) à la base locale de l'app.
 * Les rappels peuvent se déclencher app fermée, sans Flutter : on lit donc
 * la base SQLite (créée par lib/data/app_database.dart) directement ici.
 */
object HorizonDb {
    private fun open(ctx: Context): SQLiteDatabase? {
        val file = ctx.getDatabasePath("horizon.db")
        if (!file.exists()) return null
        return try {
            SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE)
        } catch (e: Exception) {
            null
        }
    }

    private fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    fun outdoorMinutesToday(ctx: Context): Int {
        val db = open(ctx) ?: return 0
        return try {
            db.rawQuery(
                "SELECT outdoor_minutes FROM daily_metrics WHERE day = ?", arrayOf(today())
            ).use { c -> if (c.moveToFirst()) c.getInt(0) else 0 }
        } catch (e: Exception) {
            0
        } finally {
            db.close()
        }
    }

    fun addPause(ctx: Context) {
        val db = open(ctx) ?: return
        try {
            val day = today()
            db.execSQL("INSERT OR IGNORE INTO daily_metrics(day) VALUES (?)", arrayOf<Any>(day))
            db.execSQL(
                "UPDATE daily_metrics SET pauses_done = pauses_done + 1 WHERE day = ?",
                arrayOf<Any>(day)
            )
        } catch (e: Exception) {
            // Base indisponible : la pause n'est simplement pas comptée.
        } finally {
            db.close()
        }
    }
}
