package com.apklive.mode_agent

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

/**
 * The Flutter shell. Everything the UI needs beyond Flutter itself lives in the
 * `mode_agent/native` channel below: notifications, copying a finished download
 * into the phone's Downloads folder, keeping the screen awake and opening links.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "mode_agent/native"
    private val channelId = "mode"
    private val notifPermissionRequest = 4101

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "notify" -> {
                            postNotification(
                                call.argument<String>("title") ?: "",
                                call.argument<String>("body") ?: ""
                            )
                            result.success(null)
                        }
                        "requestNotificationPermission" -> {
                            requestNotificationPermission()
                            result.success(null)
                        }
                        "saveToDownloads" -> {
                            val path = call.argument<String>("path") ?: ""
                            val name = call.argument<String>("name") ?: "file"
                            val mime = call.argument<String>("mime") ?: "application/octet-stream"
                            result.success(saveToDownloads(path, name, mime))
                        }
                        "keepAwake" -> {
                            val on = call.argument<Boolean>("on") ?: false
                            runOnUiThread {
                                if (on) {
                                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                } else {
                                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                }
                            }
                            result.success(null)
                        }
                        "openUrl" -> {
                            val url = call.argument<String>("url") ?: ""
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(null)
                        }
                        "exitApp" -> {
                            runOnUiThread { finishAndRemoveTask() }
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("native_error", e.message ?: e.toString(), null)
                }
            }
    }

    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), notifPermissionRequest)
            }
        }
    }

    private fun postNotification(title: String, body: String) {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(channelId, "Mode Agent", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notif = builder
            .setSmallIcon(android.R.drawable.stat_notify_chat)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(open)
            .build()
        nm.notify((System.currentTimeMillis() % 90000).toInt(), notif)
    }

    /** Copies a finished download into the public Downloads folder. */
    private fun saveToDownloads(path: String, name: String, mime: String): String {
        val src = File(path)
        if (!src.exists()) return ""
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                    put(MediaStore.MediaColumns.MIME_TYPE, mime)
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                }
                val uri: Uri? = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                if (uri == null) return ""
                contentResolver.openOutputStream(uri)?.use { out ->
                    FileInputStream(src).use { input -> input.copyTo(out) }
                }
                "${Environment.DIRECTORY_DOWNLOADS}/$name"
            } else {
                @Suppress("DEPRECATION")
                val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
                if (dir == null || (!dir.exists() && !dir.mkdirs())) return ""
                val dst = File(dir, name)
                FileInputStream(src).use { input -> dst.outputStream().use { out -> input.copyTo(out) } }
                dst.absolutePath
            }
        } catch (e: Exception) {
            ""
        }
    }
}
