package ua.toytown.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.util.AtomicFile
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import java.io.File

// Kept out of device backups. The scoped opt-in belongs only to this installation.
internal object ChatPushLocal {
    const val CHANNEL_ID = "toytown_chat"
    const val NOTIFICATION_ID = 7820
    private const val EXCHANGE_NOTIFICATION_ID = 7822
    private fun exchangeFile(context: Context) = AtomicFile(File(context.noBackupFilesDir, "exchange-push-v1"))
    private fun file(context: Context) = AtomicFile(File(context.noBackupFilesDir, "chat-push-v1"))

    @Synchronized
    fun read(context: Context): Pair<String, String>? = try {
        val values = file(context).readFully().decodeToString().split('\n')
        if (values.size == 2) values[0] to values[1] else null
    } catch (_: Exception) { null }

    @Synchronized
    fun save(context: Context, account: String, device: String) {
        val target = file(context)
        val out = target.startWrite()
        try {
            out.write("$account\n$device".encodeToByteArray())
            target.finishWrite(out)
        } catch (error: Exception) {
            target.failWrite(out)
            throw error
        }
    }

    @Synchronized
    fun exchangeEnabled(context: Context, device: String): Boolean = try {
        exchangeFile(context).readFully().decodeToString() == device
    } catch (_: Exception) { false }

    @Synchronized
    fun setExchange(context: Context, device: String, enabled: Boolean): Boolean {
        if (read(context)?.second != device) return false
        val target = exchangeFile(context)
        if (!enabled) {
            target.delete()
            context.getSystemService(NotificationManager::class.java).cancel(EXCHANGE_NOTIFICATION_ID)
            return !exchangeEnabled(context, device)
        }
        val out = target.startWrite()
        try {
            out.write(device.encodeToByteArray())
            target.finishWrite(out)
            return true
        } catch (error: Exception) {
            target.failWrite(out)
            throw error
        }
    }

    @Synchronized
    fun clear(context: Context) {
        file(context).delete()
        exchangeFile(context).delete()
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.cancel(NOTIFICATION_ID)
        manager.cancel(EXCHANGE_NOTIFICATION_ID)
    }

    fun channel(context: Context): NotificationManager {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Повідомлення ToyTown", NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
        return manager
    }

    fun canNotify(context: Context): Boolean {
        val manager = channel(context)
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return false
        if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return false
        return Build.VERSION.SDK_INT < 26 ||
            manager.getNotificationChannel(CHANNEL_ID)?.importance != NotificationManager.IMPORTANCE_NONE
    }

    @Synchronized
    fun showIfOptedIn(context: Context, device: String?, exchange: Boolean) {
        if (device == null || read(context)?.second != device || !canNotify(context)) return
        if (exchange && !exchangeEnabled(context, device)) return
        val notificationId = if (exchange) EXCHANGE_NOTIFICATION_ID else NOTIFICATION_ID
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return
        val open = PendingIntent.getActivity(
            context, notificationId, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL_ID)
        else Notification.Builder(context).setDefaults(Notification.DEFAULT_SOUND)
        val notification = builder.setSmallIcon(R.drawable.ic_chat_push)
            .setContentTitle("ToyTown")
            .setContentText(if (exchange) "Нова пропозиція обміну" else "Нове повідомлення в ToyTown")
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(open)
            .build()
        try {
            channel(context).notify(notificationId, notification)
        } catch (_: SecurityException) {
            // Permission may have been revoked after the check.
        }
    }
}

class ChatPushService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val exchange = when (message.data["kind"]) {
            "chat_notice" -> false
            "exchange_notice" -> true
            else -> return
        }
        ChatPushLocal.showIfOptedIn(this, message.data["device"], exchange)
    }
}
