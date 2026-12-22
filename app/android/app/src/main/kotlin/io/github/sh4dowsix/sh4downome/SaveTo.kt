package io.github.sh4dowsix.sh4downome

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import kotlin.concurrent.thread

/**
 * Asks where to save exported pieces with Android's own "save to" screen, and saves them there.
 * `file_selector` cannot ask where to save on Android. `piece_files.dart` on the other side.
 */
class SaveTo(private val activity: Activity) : MethodChannel.MethodCallHandler {
    /** The text waiting for a place, and the answer still owed for it. */
    private var waiting: Pair<String, MethodChannel.Result>? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "save") return result.notImplemented()
        if (waiting != null) return result.error(UNSAVED, "Already asking where to save", null)
        val asking = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(JSON)
            .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
        waiting = call.argument<String>("text").orEmpty() to result
        try {
            activity.startActivityForResult(asking, REQUEST)
        } catch (missing: ActivityNotFoundException) {
            waiting = null
            result.error(UNSAVED, missing.message, null)
        }
    }

    /** From the activity. False if the answer is not for this. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val (text, result) = waiting ?: return true
        waiting = null
        val place = data?.data
        if (resultCode != Activity.RESULT_OK || place == null) {
            result.success(false)
            return true
        }
        // A place in the cloud can take a while.
        thread(name = "saving pieces") {
            val failure = runCatching {
                val file = activity.contentResolver.openOutputStream(place, "w")
                    ?: throw IOException("Android gave nothing to write to")
                file.use { it.write(text.toByteArray()) }
            }.exceptionOrNull()
            activity.runOnUiThread {
                if (failure == null) result.success(true) else result.error(UNSAVED, failure.message, null)
            }
        }
        return true
    }

    private companion object {
        const val JSON = "application/json"
        const val UNSAVED = "unsaved"

        /** Apart from those of `file_selector`, which answers to the same activity. */
        const val REQUEST = 0x5A7E
    }
}
