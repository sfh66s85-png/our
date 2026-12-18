package com.haff77ourteam

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private var pickerResult: MethodChannel.Result? = null
    private var permissionResult: MethodChannel.Result? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ourteam/native").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            if (permissionResult != null) result.error("BUSY", "Permission request busy", null)
                            else {
                                permissionResult = result
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 741)
                            }
                        } else result.success((getSystemService(NOTIFICATION_SERVICE) as NotificationManager).areNotificationsEnabled())
                    }
                    "sync" -> {
                        val reminders = call.argument<String>("reminders") ?: "[]"
                        val widget = call.argument<String>("widget") ?: "[]"
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        ShiftNative.sync(this, reminders, widget, enabled)
                        result.success(null)
                    }
                    "exportDirectory" -> result.success(File(cacheDir, "ourteam_exports").absolutePath)
                    "shareFile" -> {
                        val file = File(call.argument<String>("path") ?: "").canonicalFile
                        require(file.isFile && file.canonicalPath.startsWith(File(cacheDir, "ourteam_exports").canonicalPath + File.separator))
                        val uri = FileProvider.getUriForFile(this, "$packageName.ourteamfiles", file)
                        val i = Intent(Intent.ACTION_SEND).apply {
                            type = call.argument<String>("mime") ?: "application/octet-stream"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            clipData = android.content.ClipData.newRawUri(file.name, uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(i, "Our Team"))
                        result.success(null)
                    }
                    "pickBackup" -> {
                        if (pickerResult != null) result.error("BUSY","File picker busy",null)
                        else {
                            pickerResult = result
                            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                type = "*/*"; addCategory(Intent.CATEGORY_OPENABLE)
                            }, 742)
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                if (call.method == "pickBackup") pickerResult = null
                if (call.method == "requestNotificationPermission") permissionResult = null
                result.error("NATIVE_ERROR", e.message, null)
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 741) {
            permissionResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            permissionResult = null
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 742) return
        val callback = pickerResult ?: return
        pickerResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) { callback.success(null); return }
        try {
            val bytes = contentResolver.openInputStream(uri)?.use { input ->
                val buffer = ByteArray(8192)
                val output = ByteArrayOutputStream()
                while (true) {
                    val n = input.read(buffer); if (n < 0) break
                    if (output.size() + n > 8 * 1024 * 1024) throw IllegalArgumentException("Backup too large")
                    output.write(buffer,0,n)
                }
                output.toByteArray()
            } ?: throw IllegalArgumentException("File unavailable")
            callback.success(bytes.toString(Charsets.UTF_8))
        } catch (e: Exception) { callback.error("BACKUP_READ", e.message, null) }
    }
}
