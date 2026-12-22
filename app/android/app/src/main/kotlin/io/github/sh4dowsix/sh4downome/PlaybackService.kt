package io.github.sh4dowsix.sh4downome

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder
import java.io.FileDescriptor
import java.io.PrintWriter

/**
 * Keeps the app playing with the screen off, from Start to Stop. Android lets an app in the
 * background play only while it shows a notification, which names the piece and section and has
 * a Stop button. Meanwhile, [Interruptions] stops playback when something else needs the sound.
 */
class PlaybackService : Service() {
    /** While playing. */
    private var interruptions: Interruptions? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP) {
            stopPlaying()
        } else {
            val piece = intent?.getStringExtra(PIECE).orEmpty()
            val section = intent?.getStringExtra(SECTION).orEmpty()
            showAsPlaying(notification(this, piece, section))
        }
        // Playback does not outlive the app, so there is nothing to start again.
        return START_NOT_STICKY
    }

    /** The app was swiped away. Then playback stops, and the notification goes. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        stopPlaying()
    }

    /**
     * `adb shell dumpsys activity service` asks this while playing. `cargo xtask phone proof` uses
     * it to learn, with the screen off, whether the sound card was kept supplied.
     */
    override fun dump(fd: FileDescriptor?, writer: PrintWriter, args: Array<out String>?) {
        writer.print(Engine.checkup())
    }

    override fun onDestroy() {
        interruptions?.stopListening()
        interruptions = null
        isRunning = false
        super.onDestroy()
    }

    private fun showAsPlaying(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        isRunning = true
        if (interruptions == null) {
            // Set first, because it may stop playback at once, and then has to stop listening.
            interruptions = Interruptions(this, ::stopPlaying).also { it.listen() }
        }
    }

    /**
     * Stop in the notification, or an interruption. Dart, if it runs, then hears from the engine
     * that playback stopped, and asks for [end].
     */
    private fun stopPlaying() {
        Engine.stop()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    companion object {
        private const val STOP = "io.github.sh4dowsix.sh4downome.STOP"
        private const val PIECE = "piece"
        private const val SECTION = "section"
        private const val CHANNEL = "playback"
        private const val NOTIFICATION_ID = 1

        /** Only touched on the main thread, where Android runs a service's own functions. */
        private var isRunning = false

        /** Playing, or now playing this instead. Only while the app can be seen, the first time. */
        fun play(context: Context, piece: String, section: String) {
            if (isRunning) {
                // Starting it again could be refused while the app is out of sight.
                context.getSystemService(NotificationManager::class.java)
                    .notify(NOTIFICATION_ID, notification(context, piece, section))
                return
            }
            val intent = Intent(context, PlaybackService::class.java)
                .putExtra(PIECE, piece)
                .putExtra(SECTION, section)
            context.startForegroundService(intent)
        }

        fun end(context: Context) {
            context.stopService(Intent(context, PlaybackService::class.java))
        }

        private fun notification(context: Context, piece: String, section: String): Notification {
            createChannel(context)
            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE,
            )
            val stop = PendingIntent.getService(
                context,
                0,
                Intent(context, PlaybackService::class.java).setAction(STOP),
                PendingIntent.FLAG_IMMUTABLE,
            )
            val stopAction = Notification.Action.Builder(
                Icon.createWithResource(context, R.drawable.ic_stop),
                "Stop",
                stop,
            ).build()
            val builder = Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(piece)
                .setContentText(section)
                .setContentIntent(open)
                .addAction(stopAction)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setCategory(Notification.CATEGORY_TRANSPORT)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                // Otherwise Android may wait up to 10 seconds before showing it.
                builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
            }
            return builder.build()
        }

        /** Quiet, so that the notification never makes a sound of its own over the clicks. */
        private fun createChannel(context: Context) {
            val channel = NotificationChannel(CHANNEL, "Playback", NotificationManager.IMPORTANCE_LOW)
            channel.setShowBadge(false)
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
}
