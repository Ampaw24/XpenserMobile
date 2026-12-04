package com.example.expenser.widget

import android.content.SharedPreferences
import org.json.JSONObject
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.TemporalAdjusters
import kotlin.math.roundToInt

/**
 * What the widgets show, worked out for [today] from the app's payload
 * (see `SpendingWidgetPayload` in Dart). Weeks start on Monday.
 */
class SpendingPulse private constructor(
    val currency: String,
    private val days: Map<LocalDate, DaySpend>,
    val today: LocalDate,
) {
    data class DaySpend(val total: Double, val count: Int)

    private val weekStart: LocalDate =
        today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))

    /** 0 for Monday through 6 for Sunday. */
    val todayIndex: Int = today.dayOfWeek.value - 1

    /** Spending per day of this week, Monday first. */
    val weekDays: List<Double> = (0L..6L).map { totalOn(weekStart.plusDays(it)) }

    val weekSpent: Double = sum(weekStart, today)

    /**
     * This week so far against the same days of last week; null until both
     * have spending, so a fresh Monday doesn't read as "↓ 100%".
     */
    val weekChangePercent: Int? =
        sum(weekStart.minusWeeks(1), today.minusWeeks(1))
            .takeIf { it > 0 && weekSpent > 0 }
            ?.let { last -> ((weekSpent - last) / last * 100).roundToInt() }

    val todaySpent: Double = totalOn(today)
    val todayCount: Int = days[today]?.count ?: 0

    /** The last seven days, today last. */
    val lastSevenDays: List<Double> = (6L downTo 0L).map { totalOn(today.minusDays(it)) }

    private fun totalOn(day: LocalDate) = days[day]?.total ?: 0.0

    private fun sum(from: LocalDate, to: LocalDate): Double {
        var day = from
        var total = 0.0
        while (!day.isAfter(to)) {
            total += totalOn(day)
            day = day.plusDays(1)
        }
        return total
    }

    companion object {
        private const val DATA_KEY = "spending_pulse"

        /** Null while signed out, before setup, or if the payload is unreadable. */
        fun from(prefs: SharedPreferences, today: LocalDate = LocalDate.now()): SpendingPulse? {
            val raw = prefs.getString(DATA_KEY, null) ?: return null
            return try {
                parse(JSONObject(raw), today)
            } catch (e: Exception) {
                null
            }
        }

        private fun parse(json: JSONObject, today: LocalDate): SpendingPulse? {
            val currency = json.optString("currency").takeIf { it.isNotEmpty() } ?: return null
            val daysJson = json.optJSONObject("days") ?: JSONObject()
            val days = HashMap<LocalDate, DaySpend>()
            for (key in daysJson.keys()) {
                val entry = daysJson.getJSONArray(key)
                days[LocalDate.parse(key)] = DaySpend(entry.getDouble(0), entry.getInt(1))
            }
            return SpendingPulse(currency, days, today)
        }
    }
}
