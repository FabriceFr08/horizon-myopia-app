package com.horizonapp.horizon

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.os.Build
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Service d'accessibilité expérimental : il ne reçoit QUE les événements
 * « défilement » et n'en garde que des compteurs par jour (nombre, minutes
 * actives, rafales rapides, amplitude). Aucun contenu, aucun nom d'app.
 *
 * Pourquoi un service d'accessibilité ? C'est le seul moyen, sur Android,
 * de savoir qu'un défilement a lieu dans une autre app. L'utilisateur doit
 * l'activer lui-même dans Réglages > Accessibilité, et peut le couper à tout
 * moment. Sa configuration (res/xml/scroll_service.xml) limite les
 * événements reçus aux seuls défilements.
 */
class ScrollMonitorService : AccessibilityService() {

    /** Heure du dernier défilement compté, pour ignorer les doublons. */
    private var lastEventMs = 0L

    /** Heures des défilements des 10 dernières secondes, pour repérer les rafales. */
    private val burst = ArrayDeque<Long>()

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || event.eventType != AccessibilityEvent.TYPE_VIEW_SCROLLED) return
        val now = System.currentTimeMillis()
        if (now - lastEventMs < 150) return // un seul geste peut produire plusieurs événements
        lastEventMs = now

        val delta = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            kotlin.math.abs(event.scrollDeltaY).toLong()
        } else 0L

        // Rafale : au moins 8 défilements en 10 secondes.
        burst.addLast(now)
        while (burst.isNotEmpty() && now - burst.first() > 10_000) burst.removeFirst()
        // Égal à 8 (et non « au moins 8 ») : une rafale n'est comptée qu'une fois.
        val isBurst = burst.size == 8

        ScrollStats.record(this, now, delta, isBurst)
    }

    override fun onInterrupt() {}
}

/**
 * Compteurs de défilement par jour, stockés dans les SharedPreferences de
 * l'app sous des clés « aaaa-mm-jj:compteur ». Ils sont gardés 14 jours,
 * puis effacés automatiquement.
 */
object ScrollStats {
    private const val PREFS = "horizon_scroll"
    private const val KEEP_DAYS = 14

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun dayKey(ms: Long) = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(ms))

    /**
     * Ajoute un défilement au jour en cours : +1 événement, l'amplitude en
     * pixels, une rafale éventuelle, et +1 minute active si c'est le premier
     * défilement de cette minute.
     */
    fun record(ctx: Context, now: Long, deltaPx: Long, burst: Boolean) {
        val p = prefs(ctx)
        val day = dayKey(now)
        val minute = now / 60_000L
        val e = p.edit()
        e.putInt("$day:events", p.getInt("$day:events", 0) + 1)
        e.putLong("$day:px", p.getLong("$day:px", 0L) + deltaPx)
        if (burst) e.putInt("$day:bursts", p.getInt("$day:bursts", 0) + 1)
        if (p.getLong("lastMinute", -1L) != minute) {
            e.putLong("lastMinute", minute)
            e.putInt("$day:minutes", p.getInt("$day:minutes", 0) + 1)
        }
        e.apply()
    }

    /** Les [days] derniers jours, du plus ancien au plus récent. */
    fun read(ctx: Context, days: Int): List<Map<String, Any>> {
        val p = prefs(ctx)
        cleanup(ctx)
        val cal = Calendar.getInstance()
        cal.add(Calendar.DAY_OF_YEAR, -(days - 1))
        val out = mutableListOf<Map<String, Any>>()
        repeat(days) {
            val day = dayKey(cal.timeInMillis)
            out.add(
                mapOf(
                    "day" to day,
                    "events" to p.getInt("$day:events", 0),
                    "activeMinutes" to p.getInt("$day:minutes", 0),
                    "bursts" to p.getInt("$day:bursts", 0),
                    "distancePx" to p.getLong("$day:px", 0L),
                )
            )
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        return out
    }

    /** Supprime les compteurs de plus de [KEEP_DAYS] jours. */
    private fun cleanup(ctx: Context) {
        val p = prefs(ctx)
        val cal = Calendar.getInstance()
        cal.add(Calendar.DAY_OF_YEAR, -KEEP_DAYS)
        val limit = dayKey(cal.timeInMillis)
        val e = p.edit()
        for (k in p.all.keys) {
            val day = k.substringBefore(':', "")
            if (day.length == 10 && day < limit) e.remove(k)
        }
        e.apply()
    }

    /** Efface tous les compteurs (bouton « Effacer » de l'écran Scroll). */
    fun clear(ctx: Context) = prefs(ctx).edit().clear().apply()

    /**
     * Vrai si l'utilisateur a activé le service dans les réglages
     * d'accessibilité. Android stocke la liste des services actifs dans une
     * seule chaîne, séparée par des « : », sous forme complète ou abrégée.
     */
    fun isEnabled(ctx: Context): Boolean {
        val enabled = Settings.Secure.getString(
            ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        return enabled.split(':').any {
            it.equals("${ctx.packageName}/${ScrollMonitorService::class.java.name}", ignoreCase = true) ||
                it.equals("${ctx.packageName}/.ScrollMonitorService", ignoreCase = true)
        }
    }
}
