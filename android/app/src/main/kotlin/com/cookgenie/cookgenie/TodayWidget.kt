package com.cookgenie.cookgenie

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.time.LocalDate

/**
 * Today's meals and what to use first. The app prepares the text for the next
 * seven days, so the widget moves on at midnight without the app being opened.
 */
class TodayWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val day = LocalDate.now().toString()
        val meals = widgetData.getString("meals_$day", null)
        val soon = widgetData.getString("soon_$day", null)
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.today_widget)
            v.setTextViewText(R.id.today_title, widgetData.getString("today", "CookGenie"))
            v.setTextViewText(
                R.id.today_meals,
                if (meals.isNullOrEmpty()) widgetData.getString("empty", "CookGenie") else meals,
            )
            if (soon.isNullOrEmpty()) {
                v.setViewVisibility(R.id.today_soon, View.GONE)
            } else {
                v.setViewVisibility(R.id.today_soon, View.VISIBLE)
                v.setTextViewText(R.id.today_soon, "${widgetData.getString("soon", "")}: $soon")
            }
            v.setOnClickPendingIntent(
                R.id.today_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
            )
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}
