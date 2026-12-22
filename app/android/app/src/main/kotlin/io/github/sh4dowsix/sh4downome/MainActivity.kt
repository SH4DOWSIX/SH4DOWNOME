package io.github.sh4dowsix.sh4downome

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.view.RoundedCorner
import android.window.OnBackInvokedDispatcher
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    /** What plays, to name it again once notifications are allowed. Null while stopped. */
    private var playing: Pair<String, String>? = null

    private val saveTo = SaveTo(this)

    override fun onCreate(savedInstanceState: Bundle?) {
        Engine.giveContext(applicationContext)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // Flutter takes back only while it has something to close. Otherwise Android would
            // close the app, which ends playback. Flutter registers after this, so it comes first.
            onBackInvokedDispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT) {
                moveTaskToBack(true)
            }
        }
        super.onCreate(savedInstanceState)
    }

    /**
     * Where pieces and settings are kept, as Windows keeps them in APPDATA, and the radius of the
     * screen's rounded corners in points, which the app fills right up to.
     */
    override fun getDartEntrypointArgs(): List<String> = listOf(filesDir.path, cornerRadius().toString())

    /** 0 for square corners, and where Android cannot tell, before Android 12. */
    private fun cornerRadius(): Float {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return 0f
        val corner = display?.getRoundedCorner(RoundedCorner.POSITION_TOP_LEFT) ?: return 0f
        return corner.radius / resources.displayMetrics.density
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // `background_play.dart` on the other side.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sh4downome/background")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        val piece = call.argument<String>("piece").orEmpty()
                        val section = call.argument<String>("section").orEmpty()
                        playing = piece to section
                        PlaybackService.play(this, piece, section)
                        askForNotificationsOnce()
                        result.success(null)
                    }
                    "end" -> {
                        playing = null
                        PlaybackService.end(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sh4downome/files").setMethodCallHandler(saveTo)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (saveTo.onActivityResult(requestCode, resultCode, data)) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    /**
     * Back with nothing left to close puts the app out of sight, as Android does for other apps,
     * so that playback goes on. Before Android 13, back comes this way.
     */
    override fun popSystemNavigator(): Boolean {
        moveTaskToBack(true)
        return true
    }

    /** Only when the app was swiped away, because back does not close it. */
    override fun onDestroy() {
        if (isFinishing) {
            thread(name = "closing engine") { Engine.close() }
        }
        super.onDestroy()
    }

    /** The first time playback starts. Without them, the app still plays with the screen off. */
    private fun askForNotificationsOnce() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) return
        val remembered = getSharedPreferences(REMEMBERED, MODE_PRIVATE)
        if (remembered.getBoolean(ASKED_FOR_NOTIFICATIONS, false)) return
        remembered.edit().putBoolean(ASKED_FOR_NOTIFICATIONS, true).apply()
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATIONS_REQUEST)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val isAllowed = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        if (requestCode != NOTIFICATIONS_REQUEST || !isAllowed) return
        val (piece, section) = playing ?: return
        // The notification was not shown while they were not allowed.
        PlaybackService.play(this, piece, section)
    }

    private companion object {
        const val REMEMBERED = "android"
        const val ASKED_FOR_NOTIFICATIONS = "askedForNotifications"
        const val NOTIFICATIONS_REQUEST = 1
    }
}
