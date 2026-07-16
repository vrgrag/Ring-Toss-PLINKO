package com.ringtoss.ringtossplinko

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Ring Toss host Activity — bridges the WebView's <input type="file">
 * selector to the native SAF chooser via a MethodChannel. Avoids adding
 * the file_picker plugin dependency (gray_part_pitfalls §1).
 *
 * Channel name is project-unique (`nexus/pick`) and MUST match the
 * literal used in `lib/hidden/web_portal.dart`.
 */
class MainActivity : FlutterActivity() {
    private val bridgeName = "nexus/pick"
    private val chooserCode = 0x6B71
    private var deferred: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, bridgeName)
            .setMethodCallHandler { call, result ->
                if (call.method == "pick") {
                    val allowMany = call.argument<Boolean>("multiple") ?: false
                    val mimes = call.argument<List<String>>("mimeTypes") ?: emptyList()
                    beginPick(allowMany, mimes, result)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun beginPick(
        allowMany: Boolean,
        mimes: List<String>,
        result: MethodChannel.Result,
    ) {
        // Any pending picker gets cancelled with an empty return so we do
        // not leave a Dart future hanging.
        deferred?.success(emptyList<String>())
        deferred = result

        val validMimes = mimes.filter { it.contains("/") }
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, allowMany)
            when {
                validMimes.isEmpty() -> type = "*/*"
                validMimes.size == 1 -> type = validMimes[0]
                else -> {
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, validMimes.toTypedArray())
                }
            }
        }

        try {
            startActivityForResult(Intent.createChooser(intent, null), chooserCode)
        } catch (e: Exception) {
            deferred = null
            result.success(emptyList<String>())
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != chooserCode) return

        val pending = deferred
        deferred = null
        if (pending == null) return

        if (resultCode != Activity.RESULT_OK || data == null) {
            pending.success(emptyList<String>())
            return
        }

        val picked = ArrayList<String>()
        val clip = data.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                picked.add(clip.getItemAt(i).uri.toString())
            }
        } else {
            data.data?.let { picked.add(it.toString()) }
        }
        pending.success(picked)
    }
}
