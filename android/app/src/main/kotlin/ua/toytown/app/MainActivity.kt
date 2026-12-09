package ua.toytown.app

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val permissionRequest = 7821

    private fun configured(): Boolean = FirebaseApp.getApps(this).isNotEmpty()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ua.toytown.app/chat_push")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "configured" -> result.success(configured())
                    "permission" -> {
                        if (!configured()) result.success(false)
                        else if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            if (permissionResult != null) result.success(false)
                            else {
                                ChatPushLocal.channel(this)
                                permissionResult = result
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), permissionRequest)
                            }
                        } else result.success(ChatPushLocal.canNotify(this))
                    }
                    "allowed" -> result.success(configured() && ChatPushLocal.canNotify(this))
                    "identity" -> {
                        val identity = ChatPushLocal.read(this)
                        result.success(identity?.let { mapOf(
                            "account" to it.first, "device" to it.second,
                            "exchange" to ChatPushLocal.exchangeEnabled(this, it.second).toString()
                        ) })
                    }
                    "token" -> {
                        if (!configured()) result.success(null)
                        else FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                            if (task.isSuccessful) result.success(task.result)
                            else result.error("push_unavailable", "FCM token unavailable", null)
                        }
                    }
                    "enable" -> {
                        val account = call.argument<String>("account")
                        val device = call.argument<String>("device")
                        if (!configured() || account.isNullOrBlank() || device.isNullOrBlank()) {
                            result.success(false)
                        } else try {
                            ChatPushLocal.save(this, account, device)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "set_exchange" -> {
                        val device = call.argument<String>("device")
                        val enabled = call.argument<Boolean>("enabled")
                        result.success(try {
                            device != null && enabled != null &&
                                ChatPushLocal.setExchange(this, device, enabled)
                        } catch (_: Exception) { false })
                    }
                    "disable" -> {
                        ChatPushLocal.clear(this)
                        result.success(null)
                        if (configured()) FirebaseMessaging.getInstance().deleteToken()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequest) return
        permissionResult?.success(ChatPushLocal.canNotify(this))
        permissionResult = null
    }
}
