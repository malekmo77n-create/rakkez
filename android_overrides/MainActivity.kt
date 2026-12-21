package com.rakkez.rakkez

import android.app.Activity
import android.content.Intent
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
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
}
