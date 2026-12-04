package com.example.expenser.widget

import android.content.Context
import android.view.View
import android.widget.RemoteViews
import com.example.expenser.R
import kotlin.math.abs

/** 4×2 widget: this week's spending, a Monday-to-Sunday chart and quick-add buttons. */
class SpendingPulseWidget : SpendingWidgetProvider() {

    override fun render(context: Context, pulse: SpendingPulse?): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_spending_pulse)
        views.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context))

        if (pulse == null) {
            views.setViewVisibility(R.id.content, View.GONE)
            views.setViewVisibility(R.id.signed_out, View.VISIBLE)
            return views
        }
        views.setViewVisibility(R.id.content, View.VISIBLE)
        views.setViewVisibility(R.id.signed_out, View.GONE)

        views.setTextViewText(R.id.week_total, money(pulse.weekSpent, pulse.currency))
        views.setImageViewBitmap(
            R.id.week_bars,
            SpendingCharts.weekBars(context, pulse.weekDays, pulse.todayIndex),
        )
        bindChange(context, views, pulse.weekChangePercent)

        views.setOnClickPendingIntent(R.id.btn_expense, addIntent(context, "expense"))
        views.setOnClickPendingIntent(R.id.btn_income, addIntent(context, "income"))
        views.setOnClickPendingIntent(R.id.btn_transfer, addIntent(context, "transfer"))
        return views
    }

    /** Less spending reads as good news (mint), more as a warning (rose). */
    private fun bindChange(context: Context, views: RemoteViews, percent: Int?) {
        if (percent == null) {
            views.setViewVisibility(R.id.week_change, View.GONE)
            return
        }
        views.setViewVisibility(R.id.week_change, View.VISIBLE)
        val (text, color, background) = when {
            percent < 0 -> Triple(
                context.getString(R.string.widget_change_down, abs(percent)),
                R.color.widget_mint,
                R.drawable.widget_chip_good,
            )
            percent > 0 -> Triple(
                context.getString(R.string.widget_change_up, percent),
                R.color.widget_rose,
                R.drawable.widget_chip_bad,
            )
            else -> Triple(
                context.getString(R.string.widget_change_same),
                R.color.widget_text_secondary,
                R.drawable.widget_chip_neutral,
            )
        }
        views.setTextViewText(R.id.week_change, text)
        views.setTextColor(R.id.week_change, context.getColor(color))
        views.setInt(R.id.week_change, "setBackgroundResource", background)
    }
}
