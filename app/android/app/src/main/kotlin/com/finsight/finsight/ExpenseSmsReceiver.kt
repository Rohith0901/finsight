package com.finsight.finsight

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Telephony

class ExpenseSmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION || !enabled(context)) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        val messages = parts.groupBy { it.originatingAddress.orEmpty() }
        val found = messages.any { (sender, texts) ->
            ExpenseSmsSignal.matches(sender, texts.joinToString("") { it.messageBody.orEmpty() })
        }
        if (!found) return

        val manager = context.getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(
                CHANNEL, "Bank expense alerts", NotificationManager.IMPORTANCE_DEFAULT
            ))
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val open = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(
            context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        // Keep the SMS, amount, and merchant out of the notification and lock screen.
        val notification = builder
            .setSmallIcon(android.R.drawable.stat_notify_more)
            .setContentTitle("New bank expense")
            .setContentText("Open FinSight to review and import the payment.")
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(tap)
            .setAutoCancel(true)
            .build()
        // One notification covers a burst because the in-app scan imports the whole inbox.
        try {
            manager.notify(NOTIFICATION, notification)
        } catch (_: SecurityException) {
            // Permission can be revoked between checking it and posting.
        }
    }

    companion object {
        private const val CHANNEL = "bank_expenses"
        private const val NOTIFICATION = 4019
        private const val PREFS = "expense_alerts"
        private const val OPT_IN = "opt_in"

        fun enabled(context: Context): Boolean =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(OPT_IN, false) &&
                context.checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED &&
                context.checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED &&
                context.getSystemService(NotificationManager::class.java).areNotificationsEnabled()

        fun setEnabled(context: Context, enable: Boolean) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(OPT_IN, enable).apply()
            if (!enable) context.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION)
        }
    }
}
