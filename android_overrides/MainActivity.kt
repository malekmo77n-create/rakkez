package com.rakkez.rakkez

import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * اختيار الكتاب: بيفتح قايمة بكل تطبيقات الملفات (زي My Files)
 * من غير فلتر على نوع الملف، لأن ملفات كتير بتتنزل بنوع غلط فبتستخبى.
 * الملف بيتنسخ جوه التطبيق فمش محتاج أي إذن.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "rakkez/pdf"
    private val requestCode = 4321
    private var pending: MethodChannel.Result? = null
    private var destPath: String? = null
    private val saveCode = 4322
    private var pendingSave: MethodChannel.Result? = null
    private var savePath: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // عدم الإزعاج وقت المذاكرة
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rakkez/dnd").setMethodCallHandler { call, result ->
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val prefs = getSharedPreferences("rakkez_dnd", Context.MODE_PRIVATE)
            try {
                when (call.method) {
                    "allowed" -> result.success(nm.isNotificationPolicyAccessGranted)
                    "openSettings" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                        result.success(null)
                    }
                    "on" -> {
                        if (!nm.isNotificationPolicyAccessGranted) {
                            result.success(false)
                        } else {
                            // نحفظ الوضع القديم عشان نرجعه زي ما كان
                            if (!prefs.contains("prev")) {
                                val p = nm.notificationPolicy
                                prefs.edit()
                                    .putInt("prev", nm.currentInterruptionFilter)
                                    .putInt("prevCat", p.priorityCategories)
                                    .putInt("prevCalls", p.priorityCallSenders)
                                    .putInt("prevMsgs", p.priorityMessageSenders)
                                    .apply()
                            }
                            // المكالمات والمنبه بيوصلوا عادي، والرسايل بس اللي بتسكت
                            var cats = NotificationManager.Policy.PRIORITY_CATEGORY_CALLS or
                                NotificationManager.Policy.PRIORITY_CATEGORY_REPEAT_CALLERS
                            if (android.os.Build.VERSION.SDK_INT >= 28) {
                                cats = cats or NotificationManager.Policy.PRIORITY_CATEGORY_ALARMS
                            }
                            nm.notificationPolicy = NotificationManager.Policy(
                                cats,
                                NotificationManager.Policy.PRIORITY_SENDERS_ANY,
                                NotificationManager.Policy.PRIORITY_SENDERS_ANY
                            )
                            nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
                            result.success(true)
                        }
                    }
                    "off" -> {
                        if (prefs.contains("prev") && nm.isNotificationPolicyAccessGranted) {
                            if (prefs.contains("prevCat")) {
                                nm.notificationPolicy = NotificationManager.Policy(
                                    prefs.getInt("prevCat", 0),
                                    prefs.getInt("prevCalls", NotificationManager.Policy.PRIORITY_SENDERS_ANY),
                                    prefs.getInt("prevMsgs", NotificationManager.Policy.PRIORITY_SENDERS_ANY)
                                )
                            }
                            val prev = prefs.getInt("prev", NotificationManager.INTERRUPTION_FILTER_ALL)
                            nm.setInterruptionFilter(
                                if (prev == NotificationManager.INTERRUPTION_FILTER_UNKNOWN) NotificationManager.INTERRUPTION_FILTER_ALL else prev
                            )
                        }
                        prefs.edit().remove("prev").remove("prevCat").remove("prevCalls").remove("prevMsgs").apply()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("dnd", e.message, null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            if (call.method == "saveFile") {
                // حفظ النسخة الاحتياطية في المكان اللي المستخدم يختاره
                pendingSave?.success(false)
                pendingSave = result
                savePath = call.argument<String>("path")
                val save = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    type = "application/octet-stream"
                    addCategory(Intent.CATEGORY_OPENABLE)
                    putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                }
                try {
                    startActivityForResult(save, saveCode)
                } catch (e: Exception) {
                    pendingSave = null
                    result.error("no_app", e.message, null)
                }
                return@setMethodCallHandler
            }
            if (call.method != "pickPdf") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            pending?.success(null)
            pending = result
            destPath = call.argument<String>("dest")
            val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                type = "*/*"
                addCategory(Intent.CATEGORY_OPENABLE)
            }
            try {
                startActivityForResult(Intent.createChooser(intent, "اختار الكتاب من"), requestCode)
            } catch (e: Exception) {
                pending = null
                result.error("no_app", e.message, null)
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == saveCode) {
            finishSave(resultCode, data?.data)
            return
        }
        if (requestCode != this.requestCode) return
        val result = pending ?: return
        pending = null
        val uri: Uri? = data?.data
        val dest = destPath
        if (resultCode != Activity.RESULT_OK || uri == null || dest == null) {
            result.success(null)
            return
        }
        Thread {
            try {
                var name = "book.pdf"
                contentResolver.query(uri, null, null, null, null)?.use { c ->
                    val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0 && c.moveToFirst()) name = c.getString(idx) ?: name
                }
                val out = File(dest)
                out.parentFile?.mkdirs()
                val input = contentResolver.openInputStream(uri) ?: throw Exception("مقدرتش أقرا الملف")
                input.use { inp -> out.outputStream().use { inp.copyTo(it) } }
                runOnUiThread { result.success(mapOf("path" to out.absolutePath, "name" to name)) }
            } catch (e: Exception) {
                runOnUiThread { result.error("copy_failed", e.message, null) }
            }
        }.start()
    }

    private fun finishSave(resultCode: Int, uri: Uri?) {
        val result = pendingSave ?: return
        pendingSave = null
        val src = savePath
        if (resultCode != Activity.RESULT_OK || uri == null || src == null) {
            result.success(false)
            return
        }
        Thread {
            try {
                val out = contentResolver.openOutputStream(uri) ?: throw Exception("مقدرتش أكتب الملف")
                out.use { o -> File(src).inputStream().use { it.copyTo(o) } }
                runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                runOnUiThread { result.error("save_failed", e.message, null) }
            }
        }.start()
    }
}
