package com.example.bookfair_manager

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.bookfair.manager/file_picker"
        private const val REQUEST_PICK_BFMSHARE = 4401
    }

    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "pickBfmshareFile") {
                    if (pendingResult != null) {
                        result.error("ALREADY_ACTIVE", "File picker is already open", null)
                        return@setMethodCallHandler
                    }
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                    }
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, REQUEST_PICK_BFMSHARE)
                } else {
                    result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_PICK_BFMSHARE) {
            val resultCallback = pendingResult
            pendingResult = null
            if (resultCallback == null) return

            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                resultCallback.success(null)
                return
            }

            val uri: Uri = data.data!!
            try {
                val fileName = queryDisplayName(uri) ?: "selected_package.bfmshare"
                val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                if (bytes == null) {
                    resultCallback.error("READ_FAILED", "Could not read selected file", null)
                } else {
                    resultCallback.success(
                        mapOf(
                            "name" to fileName,
                            "bytes" to bytes,
                        )
                    )
                }
            } catch (e: Exception) {
                resultCallback.error("READ_ERROR", e.message, null)
            }
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) return cursor.getString(idx)
                }
            }
        return uri.lastPathSegment
    }
}
