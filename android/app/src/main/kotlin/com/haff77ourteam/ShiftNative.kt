package com.haff77ourteam

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.widget.RemoteViews
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@Suppress("DEPRECATION")
object ShiftNative {
    private const val PREFS = "ourteam_native_v1"
    private const val CHANNEL = "ourteam_shifts"
    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun alarm(context: Context, id: String): PendingIntent {
        val intent = Intent(context, ShiftAlarmReceiver::class.java).apply { putExtra("id", id) }
        return PendingIntent.getBroadcast(context, id.toInt(), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }
    private fun read(context: Context): JSONArray =
        try { JSONArray(prefs(context).getString("reminders", "[]") ?: "[]") } catch (_: Exception) { JSONArray() }
    fun sync(context: Context, reminders: String, widget: String, enabled: Boolean) {
        val manager = (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager)
        val previous = read(context)
        for (i in 0 until previous.length()) manager.cancel(alarm(context, previous.getJSONObject(i).getString("id")))
        prefs(context).edit().putString("reminders", if(enabled) reminders else "[]").putString("widget",widget).apply()
        reschedule(context)
        updateWidgets(context)
    }
    fun reschedule(context: Context) {
        val manager = (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager)
        val nm = (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
        if (!nm.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val rows = read(context)
        for (i in 0 until rows.length()) {
            val item = rows.getJSONObject(i)
            val time = item.getLong("timeMs")
            if (time > System.currentTimeMillis()) manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,alarm(context,item.getString("id")))
        }
    }
    fun deliver(context: Context, id: String) {
        val rows = read(context)
        val item = (0 until rows.length()).map{rows.getJSONObject(it)}.firstOrNull{it.getString("id")==id} ?: return
        val delay = System.currentTimeMillis() - item.getLong("timeMs")
        if (delay < 0 || delay > 12 * 60 * 60 * 1000L) return
        val nm = (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
        if (!nm.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(NotificationChannel(CHANNEL, "Shift reminders", NotificationManager.IMPORTANCE_HIGH))
        val open = PendingIntent.getActivity(context,0,Intent(context,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context,CHANNEL) else Notification.Builder(context)
        val n = builder.setSmallIcon(R.drawable.ic_shift_notification).setContentTitle(item.getString("title")).setContentText(item.getString("body"))
            .setStyle(Notification.BigTextStyle().bigText(item.getString("body"))).setContentIntent(open).setAutoCancel(true).build()
        nm.notify(id.toInt(),n)
        updateWidgets(context)
    }
    fun updateWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context,ShiftWidget::class.java))
        val data = try { JSONArray(prefs(context).getString("widget","[]") ?: "[]") } catch (_: Exception) { JSONArray() }
        val today = SimpleDateFormat("yyyy-MM-dd",Locale.US).format(Date())
        val next = (0 until data.length()).map{data.getJSONObject(it)}.firstOrNull {
            it.getString("date") >= today && it.getString("kind") != "rest" && !it.optBoolean("leave")
        }
        val open = PendingIntent.getActivity(context,1,Intent(context,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        ids.forEach { id ->
            val views = RemoteViews(context.packageName,R.layout.shift_widget)
            views.setTextViewText(R.id.widget_group,next?.optString("group") ?: "Open Our Team")
            views.setTextViewText(R.id.widget_shift,next?.optString("shift") ?: "—")
            views.setTextViewText(R.id.widget_date,next?.optString("date") ?: "افتح التطبيق / Open app")
            views.setOnClickPendingIntent(R.id.widget_root,open)
            manager.updateAppWidget(id,views)
        }
    }
}

class ShiftAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) { intent.getStringExtra("id")?.let{ShiftNative.deliver(context,it)} }
}
class ShiftBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) { ShiftNative.reschedule(context);ShiftNative.updateWidgets(context) }
}
class ShiftWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) = ShiftNative.updateWidgets(context)
}
