package com.vadikmf.pokupki

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/** Напоминание «Купить <позиция>» по времени (WorkManager, без Google Play). */
object Reminders {
    const val CHANNEL_ID = "shopping_reminders"

    fun ensureChannel(context: Context) {
        val ch = NotificationChannel(
            CHANNEL_ID, "Напоминания", NotificationManager.IMPORTANCE_DEFAULT,
        )
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(ch)
    }

    fun schedule(context: Context, item: Item, atMillis: Long) {
        val delay = atMillis - System.currentTimeMillis()
        val request = OneTimeWorkRequestBuilder<ReminderWorker>()
            .setInitialDelay(maxOf(delay, 0L), TimeUnit.MILLISECONDS)
            .setInputData(
                Data.Builder()
                    .putString("name", item.name)
                    .putString("id", item.id)
                    .build(),
            )
            .build()
        WorkManager.getInstance(context.applicationContext)
            .enqueueUniqueWork("remind_" + item.id, ExistingWorkPolicy.REPLACE, request)
    }

    fun cancel(context: Context, itemId: String) {
        WorkManager.getInstance(context.applicationContext).cancelUniqueWork("remind_$itemId")
    }

    fun hasPermission(context: Context): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
}

class ReminderWorker(appContext: Context, params: WorkerParameters) :
    Worker(appContext, params) {

    override fun doWork(): Result {
        val name = inputData.getString("name") ?: return Result.failure()
        val id = inputData.getString("id") ?: ""

        Reminders.ensureChannel(applicationContext)
        if (!Reminders.hasPermission(applicationContext)) return Result.success()

        val intent = Intent(applicationContext, MainActivity::class.java)
            .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val pi = PendingIntent.getActivity(
            applicationContext, id.hashCode(), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(applicationContext, Reminders.CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Купить")
            .setContentText(name)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()
        val nm = NotificationManagerCompat.from(applicationContext)
        try {
            nm.notify(("remind_" + id).hashCode(), notification)
        } catch (_: SecurityException) {
            // разрешение на уведомления отозвано
        }
        return Result.success()
    }
}
