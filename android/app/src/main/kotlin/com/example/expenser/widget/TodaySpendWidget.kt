package com.example.expenser.widget

import android.content.Context
import android.view.View
import android.widget.RemoteViews
import com.example.expenser.R

/** 2×2 widget: today's spending, a seven-day trend and an add-expense button. */
class TodaySpendWidget : SpendingWidgetProvider() {

    override fun render(context: Context, pulse: SpendingPulse?): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_today_spend)
        views.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context))

        if (pulse == null) {
            views.setViewVisibility(R.id.content, View.GONE)
            views.setViewVisibility(R.id.signed_out, View.VISIBLE)
            return views
        }
        views.setViewVisibility(R.id.content, View.VISIBLE)
        views.setViewVisibility(R.id.signed_out, View.GONE)

        views.setTextViewText(R.id.today_total, money(pulse.todaySpent, pulse.currency))
        views.setTextViewText(
            R.id.today_count,
            if (pulse.todayCount == 0) {
                context.getString(R.string.widget_no_spending)
            } else {
                context.resources.getQuantityString(
                    R.plurals.widget_transactions,
                    pulse.todayCount,
                    pulse.todayCount,
                )
            },
        )
        views.setImageViewBitmap(
            R.id.today_trend,
            SpendingCharts.sparkline(context, pulse.lastSevenDays),
        )
        views.setOnClickPendingIntent(R.id.btn_add, addIntent(context, "expense"))
        return views
    }
}
