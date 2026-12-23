package com.horizonapp.horizon

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Build
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * Temps d'écran allumé, jour par jour, à partir des événements
 * « écran allumé / écran éteint » d'Android (Android 9 et plus).
 * Rien ne quitte le téléphone : le résultat est renvoyé à l'app.
 */
object ScreenUsage {

    /**
     * Minutes d'écran allumé pour chacun des [days] derniers jours (aujourd'hui
     * compris), dont les minutes passées entre [nightStart] et [nightEnd] heures.
     *
     * On utilise les événements SCREEN_INTERACTIVE / SCREEN_NON_INTERACTIVE
     * plutôt que le temps passé dans chaque app : on mesure ainsi le temps
     * réel devant l'écran, sans jamais savoir quelles apps sont utilisées.
     * Une période à cheval sur deux jours ou sur 22 h est découpée minute
     * par minute, pour être comptée au bon endroit.
     */
    fun compute(context: Context, days: Int, nightStart: Int, nightEnd: Int): List<Map<String, Any>> {
        // Ces événements n'existent qu'à partir d'Android 9.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return emptyList()

        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, 0)
        cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        cal.add(Calendar.DAY_OF_YEAR, -(days - 1))
        val start = cal.timeInMillis
        val end = System.currentTimeMillis()

        // 1. Reconstituer les périodes « écran allumé ».
        val intervals = mutableListOf<Pair<Long, Long>>()
        val events = usm.queryEvents(start, end)
        val ev = UsageEvents.Event()
        var onSince: Long? = null
        var sawAny = false
        while (events.hasNextEvent()) {
            events.getNextEvent(ev)
            when (ev.eventType) {
                UsageEvents.Event.SCREEN_INTERACTIVE -> {
                    if (onSince == null) onSince = ev.timeStamp
                    sawAny = true
                }
                UsageEvents.Event.SCREEN_NON_INTERACTIVE -> {
                    // Écran déjà allumé au début de la période : on part du début.
                    val from = onSince ?: (if (!sawAny) start else null)
                    if (from != null && ev.timeStamp > from) intervals.add(from to ev.timeStamp)
                    onSince = null
                    sawAny = true
                }
            }
        }
        onSince?.let { if (end > it) intervals.add(it to end) }

        // 2. Répartir chaque période par jour et par heure.
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        val screenMs = LinkedHashMap<String, Long>()
        val nightMs = LinkedHashMap<String, Long>()
        val c = Calendar.getInstance()
        c.timeInMillis = start
        repeat(days) {
            val key = fmt.format(c.time)
            screenMs[key] = 0L
            nightMs[key] = 0L
            c.add(Calendar.DAY_OF_YEAR, 1)
        }

        val step = Calendar.getInstance()
        for ((a, b) in intervals) {
            var t = a
            while (t < b) {
                step.timeInMillis = t
                // Avancer jusqu'à la fin de la minute en cours (ou la fin de la période).
                val nextMinute = (t / 60_000L + 1) * 60_000L
                val chunkEnd = minOf(nextMinute, b)
                val key = fmt.format(step.time)
                val hour = step.get(Calendar.HOUR_OF_DAY)
                val len = chunkEnd - t
                screenMs[key] = (screenMs[key] ?: 0L) + len
                if (isNight(hour, nightStart, nightEnd)) {
                    nightMs[key] = (nightMs[key] ?: 0L) + len
                }
                t = chunkEnd
            }
        }

        return screenMs.keys.map { key ->
            mapOf(
                "day" to key,
                "screenMinutes" to ((screenMs[key] ?: 0L) / 60_000L).toInt(),
                "nightMinutes" to ((nightMs[key] ?: 0L) / 60_000L).toInt(),
            )
        }
    }

    /** Vrai si [hour] est dans la plage de nuit, y compris quand elle passe minuit (22 h → 6 h). */
    private fun isNight(hour: Int, start: Int, end: Int): Boolean =
        if (start > end) hour >= start || hour < end else hour in start until end
}
