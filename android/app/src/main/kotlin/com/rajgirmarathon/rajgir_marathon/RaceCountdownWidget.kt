package com.rajgirmarathon.rajgir_marathon

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar
import java.util.TimeZone

/** Home-screen race countdown. Days are worked out here, so it stays right without opening the app. */
class RaceCountdownWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val distance = widgetData.getString("race_distance", null) ?: "Rajgir Marathon"
        val bib = widgetData.getString("race_bib", null)
        val start = widgetData.getString("race_start", null) ?: ""

        val ist = TimeZone.getTimeZone("Asia/Kolkata")
        val now = Calendar.getInstance(ist)
        val race = Calendar.getInstance(ist).apply {
            set(2027, Calendar.NOVEMBER, 21, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val today = (now.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }
        val days = ((race.timeInMillis - today.timeInMillis) / 86_400_000L).toInt()

        val (big, label) = when {
            days > 1 -> Pair(days.toString(), "days to go")
            days == 1 -> Pair("1", "day to go")
            days == 0 -> Pair("Today", "race day")
            else -> Pair("Done", "see your result")
        }

        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        val tap = PendingIntent.getActivity(
            context, 0, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.race_widget).apply {
                setTextViewText(R.id.widget_days, big)
                setTextViewText(R.id.widget_label, label)
                setTextViewText(R.id.widget_race, distance)
                setTextViewText(
                    R.id.widget_bib,
                    if (bib.isNullOrBlank()) "Bib pending" else "Bib #$bib" +
                        if (start.isBlank()) "" else " · $start",
                )
                setOnClickPendingIntent(R.id.widget_root, tap)
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
