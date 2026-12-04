package com.example.expenser.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.text.SpannableString
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.widget.RemoteViews
import com.example.expenser.MainActivity
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import es.antonborri.home_widget.HomeWidgetScheduler
import java.text.NumberFormat
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale

/**
 * Shared behaviour of the Spending Pulse widgets: reads the app's payload,
 * renders each placed widget and redraws itself just after midnight so
 * "today" and "this week" follow the clock while the app is closed.
 */
abstract class SpendingWidgetProvider : HomeWidgetProvider() {

    protected abstract fun render(context: Context, pulse: SpendingPulse?): RemoteViews

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val pulse = SpendingPulse.from(widgetData)
        appWidgetIds.forEach { appWidgetManager.updateAppWidget(it, render(context, pulse)) }
        scheduleMidnightRefresh(context)
    }

    /**
     * Android does not redraw widgets after an app update or a clock change,
     * which would leave them blank or showing the wrong day.
     */
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action !in REDRAW_ACTIONS) return
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, javaClass))
        if (ids.isNotEmpty()) onUpdate(context, manager, ids)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        HomeWidgetScheduler.cancel(context, javaClass.name)
    }

    private fun scheduleMidnightRefresh(context: Context) {
        val zone = ZoneId.systemDefault()
        val tomorrow = LocalDate.now(zone).plusDays(1)
        // A second time covers an alarm the system drops.
        val times = listOf(tomorrow, tomorrow.plusDays(1)).map {
            it.atStartOfDay(zone).plusSeconds(MIDNIGHT_GRACE_SECONDS).toInstant().toEpochMilli()
        }
        HomeWidgetScheduler.schedule(context, javaClass.name, times)
    }

    protected companion object {
        private const val MIDNIGHT_GRACE_SECONDS = 5L
        private val REDRAW_ACTIONS = setOf(
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
        )
        private const val LINK_BASE = "xpenser://widget"

        fun openAppIntent(context: Context): PendingIntent =
            launch(context, "$LINK_BASE/open?homeWidget=1")

        /** [type] matches a Dart `TransactionType` name. */
        fun addIntent(context: Context, type: String): PendingIntent =
            launch(context, "$LINK_BASE/add?type=$type&homeWidget=1")

        private fun launch(context: Context, link: String): PendingIntent =
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(link))

        /** "GHS 846.20" with the currency code smaller and dimmed, as in the app. */
        fun money(amount: Double, currency: String): CharSequence {
            val number = NumberFormat.getNumberInstance(Locale.US).apply {
                minimumFractionDigits = 2
                maximumFractionDigits = 2
            }.format(amount)
            return SpannableString("$currency $number").apply {
                setSpan(RelativeSizeSpan(0.62f), 0, currency.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                setSpan(
                    ForegroundColorSpan(Color.argb(170, 255, 255, 255)),
                    0,
                    currency.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                )
            }
        }
    }
}
